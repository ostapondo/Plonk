// The inside of a sandbox: the worker thread that sandbox.ts starts for one
// script. QuickJS compiled to WebAssembly is a separate engine with a heap of
// its own, so a script has no Node to escape into: no process, no require, no
// fetch, no files. node:vm would not do, because its own documentation says it
// is not a security boundary.
import { parentPort, workerData } from "node:worker_threads";
import variant from "@jitl/quickjs-wasmfile-release-sync";
import {
  newQuickJSWASMModuleFromVariant,
  newVariant,
  type QuickJSContext,
  type QuickJSDeferredPromise,
  type QuickJSHandle,
  type QuickJSRuntime,
  type QuickJSSyncVariant,
} from "quickjs-emscripten-core";
import { tooLong, type FromEngine, type Limits, type Outcome, type Reply, type Start } from "./limits.js";

// Its types describe the CommonJS build, where the default is one level deeper.
const VARIANT = variant as unknown as QuickJSSyncVariant;

/** What the engine was built to start with. */
const PAGES = 256;

// Runs first, inside the sandbox. Everything crosses as JSON strings, so no
// object of ours is ever reachable from there.
const PRELUDE = `(names) => {
  const call = globalThis.__call, log = globalThis.__log, lose = globalThis.__lost, plonk = {};
  delete globalThis.__call; delete globalThis.__log; delete globalThis.__lost;
  const ask = async (name, args = {}) => JSON.parse(await call(name, JSON.stringify(args)));
  const asked = new WeakSet();
  for (const name of names)
    plonk[name] = (args) => { const answer = ask(name, args); asked.add(answer); return answer; };
  const show = (v) => {
    if (typeof v === "string") return v;
    try { return v instanceof Error ? String(v) : JSON.stringify(v) ?? String(v); } catch { return "(cannot be shown)"; }
  };
  const print = (...parts) => log(parts.map(show).join(" "));
  globalThis.plonk = new Proxy(Object.freeze(plonk), {
    get(target, name) {
      if (name in target || typeof name === "symbol" || name === "then") return target[name];
      const error = new TypeError("plonk." + name + " does not exist in a script");
      lose(String(error), false);
      throw error;
    },
  });
  // forEach drops the promises an async callback returns, and their errors. A
  // call handed straight back is not one: it may be kept, and is counted anyway.
  const each = Array.prototype.forEach;
  Array.prototype.forEach = function (visit, self) {
    each.call(this, (...args) => {
      const result = visit.apply(self, args);
      if (result instanceof Promise && !asked.has(result)) result.catch((e) => lose(e?.name === "Error" ? e.message : String(e), true));
    });
  };
  globalThis.console = { log: print, info: print, warn: print, error: print, debug: print };
}`;

/** What the model meant to send, without the fence it may have put round it
 * or the semicolon that would keep an expression from being one. */
function clean(code: string): string {
  const fenced = /^[^`]*```\w*\r?\n([\s\S]*?)\r?\n?```\s*$/.exec(code);
  return (fenced ? fenced[1] : code).trim().replace(/;$/, "");
}

function cut(text: string, max: number, advice = ""): string {
  if (text.length <= max) return text;
  return `${text.slice(0, max)}\n--- cut at ${max} of ${text.length} characters${advice} ---`;
}

const message = (err: unknown): string => (err instanceof Error ? err.message : String(err));

class Engine {
  private readonly logs: string[] = [];
  private readonly refused: string[] = [];
  private readonly pending = new Map<number, QuickJSDeferredPromise>();
  private logged = 0;
  private calls = 0;
  private replies = 0;
  private spentMs = 0;
  private deadline = Infinity;
  private stopped = false;
  private finished = false;
  private unawaited = false;
  private outcome?: { json?: string; error?: string };

  constructor(
    private readonly runtime: QuickJSRuntime,
    private readonly context: QuickJSContext,
    private readonly names: string[],
    private readonly limits: Limits,
    private readonly send: (message: FromEngine) => void
  ) {
    runtime.setInterruptHandler(() => (this.stopped ||= Date.now() > this.deadline));
  }

  start(code: string): void {
    this.install();
    this.turn(
      () =>
        this.evaluate(`(${PRELUDE})(${JSON.stringify(this.names)})`) ??
        this.evaluate(this.wrap(clean(code)), "code.js") ??
        this.drain()
    );
  }

  answer(reply: Reply): void {
    this.replies++;
    const promise = this.pending.get(reply.id);
    this.pending.delete(reply.id);
    if (this.finished || !promise) return;
    if (reply.error !== undefined) this.refuse(reply.error);
    this.turn(() => {
      const { context } = this;
      const handle = reply.error === undefined ? context.newString(reply.json ?? "null") : context.newError(reply.error);
      if (reply.error === undefined) promise.resolve(handle);
      else promise.reject(handle);
      handle.dispose();
      return this.drain();
    });
  }

  private refuse(error: string, dropped = false): void {
    // The script has returned, so nothing in it can have dealt with this.
    if (this.outcome || dropped) this.unawaited = true;
    const line = cut(error, this.limits.errorChars);
    if (this.refused.length < this.limits.calls && !this.refused.includes(line)) this.refused.push(line);
  }

  /** Runs engine work against what is left of the CPU budget, then either
   * finishes or says it is waiting. Calls nobody awaited are waited for too:
   * they have already been made. */
  private turn(work: () => string | undefined): void {
    const began = Date.now();
    this.deadline = began + this.limits.cpuMs - this.spentMs;
    let failure: string | undefined;
    try {
      failure = work();
    } catch (err) {
      failure = `the sandbox stopped: ${message(err)}`;
    }
    this.spentMs += Date.now() - began;
    this.deadline = Infinity;
    // A built-in that never yields can overrun without being interrupted.
    if (this.stopped || this.spentMs > this.limits.cpuMs) failure = tooLong(this.limits);
    if (failure !== undefined) this.finish({ error: cut(failure, this.limits.errorChars) });
    else if (this.pending.size > 0) this.send({ waiting: this.replies });
    else this.finish(this.outcome ?? { error: "the code waits for something that never finishes" });
  }

  private finish(outcome: { json?: string; error?: string }): void {
    this.finished = true;
    const { logs, refused, unawaited } = this;
    this.send({ outcome: { ...outcome, logs, refused, unawaited } satisfies Outcome });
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
  private wrap(source: string): string {
    // A script that ends by calling its own main() means its answer.
    const called = source.replace(/\n[ \t]*([\w$]+\(\))$/, "\nreturn $1");
    const code = called !== source && this.evaluate(`async () => {${called}\n}`) === undefined ? called : source;
    const whole = this.evaluate(`async () => (${code}\n)`) === undefined;
    const main = whole
      ? `async () => { const v = await (${code}\n); return typeof v === "function" ? v(plonk) : v; }`
      : `async () => {${code}\n}`;
    return (
      `((done, main) => { delete globalThis.__done; main().then(v => JSON.stringify(v)).then(v => done(true, v),` +
      ` e => { const known = e instanceof Error; done(false, known ? (e.name === "Error" ? "" : e.name + ": ") + e.message` +
      ` : String(e), known ? String(e.stack) : ""); }); })(globalThis.__done, ${main})`
    );
  }

  private drain(): string | undefined {
    const result = this.runtime.executePendingJobs();
    if (result.error) return this.describe(result.error);
    result.dispose();
    return undefined;
  }

  private describe(handle: QuickJSHandle): string {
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
    const string = (handle: QuickJSHandle) =>
      context.typeof(handle) === "string" ? context.getString(handle) : undefined;
    define("__log", (line) => this.log(string(line) ?? ""));
    define("__lost", (error, dropped) => this.refuse(string(error) ?? "", context.dump(dropped) === true));
    define("__done", (ok, value, stack) => {
      const text = string(value);
      this.outcome =
        context.dump(ok) === true
          ? { json: text && cut(text, this.limits.resultChars, "; return only the fields you need") }
          : { error: cut(text ?? "the code threw undefined", this.limits.errorChars) + at(string(stack)) };
    });
    define("__call", (name, args) => this.call(string(name) ?? "", string(args) ?? "{}"));
  }

  private log(line: string): void {
    if (this.logged > this.limits.logChars) return;
    this.logged += line.length + 1;
    this.logs.push(this.logged > this.limits.logChars ? "(more output was dropped)" : line);
  }

  private call(name: string, args: string) {
    const promise = this.context.newPromise();
    const refusal =
      ++this.calls > this.limits.calls
        ? `more than ${this.limits.calls} calls in one run`
        : args.length > this.limits.argumentChars
          ? `plonk.${name}: arguments over ${this.limits.argumentChars} characters`
          : undefined;
    if (refusal) {
      this.refuse(refusal);
      const handle = this.context.newError(refusal);
      promise.reject(handle);
      handle.dispose();
    } else {
      this.pending.set(this.calls, promise);
      this.send({ call: this.calls, name, args });
    }
    return promise.handle;
  }
}

function at(stack?: string): string {
  const line = /code\.js:(\d+)/.exec(stack ?? "")?.[1];
  return line ? ` (line ${line})` : "";
}

if (parentPort) {
  const port = parentPort;
  const { code, names, limits } = workerData as Start;
  // A memory that cannot grow past its cap. The engine has a limit of its own,
  // which in this build counts almost nothing.
  const wasmMemory = new WebAssembly.Memory({ initial: PAGES, maximum: limits.memoryPages });
  const runtime = (await newQuickJSWASMModuleFromVariant(newVariant(VARIANT, { wasmMemory }))).newRuntime();
  runtime.setMaxStackSize(256 << 10);
  const engine = new Engine(runtime, runtime.newContext(), names, limits, (sent) => port.postMessage(sent));
  port.on("message", (reply: Reply) => engine.answer(reply));
  engine.start(code);
}
