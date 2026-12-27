// Runs a model's JavaScript where it can reach nothing but the functions it is
// handed. QuickJS compiled to WebAssembly: a separate engine with a heap of its
// own, so there is no Node in there to escape into — no process, no require,
// no fetch, no files. node:vm would not do, because its own documentation says
// it is not a security boundary.
import variant from "@jitl/quickjs-wasmfile-release-sync";
import {
  newQuickJSWASMModuleFromVariant,
  newVariant,
  type QuickJSContext,
  type QuickJSRuntime,
  type QuickJSSyncVariant,
} from "quickjs-emscripten-core";

// Its types describe the CommonJS build, where the default is one level deeper.
const VARIANT = variant as unknown as QuickJSSyncVariant;

/** What the engine was built to start with. */
const PAGES = 256;

export type HostFunction = (args: unknown) => Promise<unknown>;

export interface Outcome {
  value?: unknown;
  error?: string;
  logs: string[];
}

export interface Limits {
  /** Time spent running code, not time spent waiting for Plonk or the user. */
  cpuMs: number;
  /** WebAssembly pages, 64 KB each. */
  memoryPages: number;
  calls: number;
  logChars: number;
}

export const LIMITS: Limits = { cpuMs: 2_000, memoryPages: 1_024, calls: 100, logChars: 8_000 };

// Runs first, inside the sandbox. Everything crosses as JSON strings, so no
// object of ours is ever reachable from there.
const PRELUDE = `(names) => {
  const call = globalThis.__call, log = globalThis.__log, plonk = {};
  delete globalThis.__call; delete globalThis.__log;
  for (const name of names)
    plonk[name] = async (args = {}) => JSON.parse(await call(name, JSON.stringify(args)));
  const show = (v) => typeof v === "string" ? v : v instanceof Error ? String(v) : JSON.stringify(v) ?? String(v);
  const print = (...parts) => log(parts.map(show).join(" "));
  globalThis.plonk = Object.freeze(plonk);
  globalThis.console = { log: print, info: print, warn: print, error: print };
}`;

/** What the model meant to send, without the fence it may have put round it
 * or the semicolon that would keep an expression from being one. */
export function clean(code: string): string {
  const fenced = /^\s*```\w*\n([\s\S]*?)\n?```\s*$/.exec(code);
  return (fenced ? fenced[1] : code).trim().replace(/;$/, "");
}

export async function runInSandbox(
  code: string,
  functions: Map<string, HostFunction>,
  limits: Limits = LIMITS
): Promise<Outcome> {
  // A module per run, with a memory that cannot grow past its cap. The engine
  // has a memory limit of its own, which in this build counts almost nothing.
  // A run that exhausts its memory can leave the engine unusable, so it is
  // dropped whole rather than taken apart.
  const quickjs = await newQuickJSWASMModuleFromVariant(
    newVariant(VARIANT, { wasmMemory: new WebAssembly.Memory({ initial: PAGES, maximum: limits.memoryPages }) })
  );
  const runtime = quickjs.newRuntime();
  runtime.setMaxStackSize(256 << 10);
  const context = runtime.newContext();
  const run = new Run(runtime, context, functions, limits);
  try {
    return await run.start(code);
  } catch (err) {
    return { error: `the sandbox stopped: ${message(err)}`, logs: run.logs };
  }
}

const message = (err: unknown): string => (err instanceof Error ? err.message : String(err));

class Run {
  readonly logs: string[] = [];
  private logged = 0;
  private calls = 0;
  private spentMs = 0;
  private deadline = 0;
  private stopped = false;
  private outcome?: { value?: unknown; error?: string };
  private readonly inFlight = new Set<Promise<void>>();

  constructor(
    private readonly runtime: QuickJSRuntime,
    private readonly context: QuickJSContext,
    private readonly functions: Map<string, HostFunction>,
    private readonly limits: Limits
  ) {
    runtime.setInterruptHandler(() => (this.stopped ||= Date.now() > this.deadline));
  }

  async start(code: string): Promise<Outcome> {
    this.install();
    const stopped = this.slice(() => {
      const names = JSON.stringify([...this.functions.keys()]);
      return this.evaluate(`(${PRELUDE})(${names})`) ?? this.evaluate(this.wrap(clean(code)), "code.js");
    });
    let failure = stopped ?? this.slice(() => this.drain());
    // Calls nobody awaited are waited for too: they have already been made.
    while (!failure && !this.stopped && (this.inFlight.size > 0 || this.runtime.hasPendingJob())) {
      if (this.inFlight.size > 0) await Promise.race(this.inFlight);
      failure = this.slice(() => this.drain());
    }
    await Promise.all(this.inFlight);
    if (this.stopped) {
      failure = `stopped after ${this.limits.cpuMs / 1000}s of computing; is there an endless loop?`;
    }
    if (failure) return { error: failure, logs: this.logs };
    return { ...(this.outcome ?? { error: "the code waits for something that never finishes" }), logs: this.logs };
  }

  /** Runs engine work against what is left of the CPU budget. */
  private slice(work: () => string | undefined): string | undefined {
    const began = Date.now();
    this.deadline = began + this.limits.cpuMs - this.spentMs;
    try {
      return work();
    } finally {
      this.spentMs += Date.now() - began;
    }
  }

  private evaluate(source: string, file = "plonk.js"): string | undefined {
    const result = this.context.evalCode(source, file);
    if (result.error) return this.describe(result.error);
    result.value.dispose();
    return undefined;
  }

  /** The code as the body of an async function, or, when all of it is one
   * expression, that expression's value. Models send whole functions and calls
   * without a `return`; as a body those would drop their answer and look like
   * a success that did nothing. Nothing precedes the code on a line of its
   * own, so line numbers in errors are the model's. */
  private wrap(code: string): string {
    const whole = this.evaluate(`async () => (${code}\n)`) === undefined;
    const main = whole
      ? `async () => { const v = await (${code}\n); return typeof v === "function" ? v() : v; }`
      : `async () => {${code}\n}`;
    return (
      `((done, main) => { delete globalThis.__done; main().then(v => JSON.stringify(v)).then(v => done(true, v),` +
      ` e => done(false, e instanceof Error ? (e.name === "Error" ? "" : e.name + ": ") + e.message : String(e))); })(globalThis.__done, ${main})`
    );
  }

  private drain(): string | undefined {
    const result = this.runtime.executePendingJobs();
    if (result.error) return this.describe(result.error);
    result.dispose();
    return undefined;
  }

  private describe(handle: Parameters<QuickJSContext["dump"]>[0]): string {
    const error = this.context.dump(handle) as { name?: string; message?: string; stack?: string } | string;
    handle.dispose();
    if (typeof error !== "object" || error === null) return String(error);
    return `${error.name ?? "Error"}: ${error.message ?? ""}${at(error.stack)}`;
  }

  private install(): void {
    const { context } = this;
    const define = (name: string, fn: Parameters<QuickJSContext["newFunction"]>[1]) => {
      const handle = context.newFunction(name, fn);
      context.setProp(context.global, name, handle);
      handle.dispose();
    };
    define("__log", (line) => this.log(context.getString(line)));
    define("__done", (ok, value) => {
      const text = context.typeof(value) === "undefined" ? undefined : context.getString(value);
      this.outcome =
        context.dump(ok) === true
          ? { value: text === undefined ? undefined : JSON.parse(text) }
          : { error: text ?? "the code threw undefined" };
    });
    define("__call", (name, args) => this.call(context.getString(name), context.getString(args)));
  }

  private log(line: string): void {
    if (this.logged > this.limits.logChars) return;
    this.logged += line.length;
    this.logs.push(this.logged > this.limits.logChars ? "(more output was dropped)" : line);
  }

  private call(name: string, args: string) {
    const { context } = this;
    const promise = context.newPromise();
    const work = this.answer(name, args).then(
      (value) => {
        const handle = context.newString(JSON.stringify(value) ?? "null");
        promise.resolve(handle);
        handle.dispose();
      },
      (err) => {
        const handle = context.newError(message(err));
        promise.reject(handle);
        handle.dispose();
      }
    );
    const tracked: Promise<void> = work.catch(() => {}).then(() => void this.inFlight.delete(tracked));
    this.inFlight.add(tracked);
    return promise.handle;
  }

  private async answer(name: string, args: string): Promise<unknown> {
    if (++this.calls > this.limits.calls) throw new Error(`more than ${this.limits.calls} calls in one run`);
    const fn = this.functions.get(name);
    if (!fn) throw new Error(`plonk.${name} does not exist`);
    return fn(JSON.parse(args));
  }
}

function at(stack?: string): string {
  const line = /code\.js:(\d+)/.exec(stack ?? "")?.[1];
  return line ? ` (line ${line})` : "";
}
