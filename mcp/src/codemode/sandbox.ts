// Runs a model's JavaScript where it can reach nothing but the functions it is
// handed. The engine is in engine.ts, on a thread of its own: some of its
// built-ins loop without ever asking whether to stop, and a thread can be ended
// from outside while everything else goes on answering.
import { Worker } from "node:worker_threads";
import { LIMITS, tooLong, type FromEngine, type Limits, type Outcome, type Reply, type Start } from "./limits.js";

/** Takes the arguments as the script gave them, answers with JSON. */
export type HostFunction = (args: unknown) => Promise<string>;

/** How long past the CPU limit the engine gets to stop by itself. */
const GRACE_MS = 1_000;

export interface Options {
  limits?: Partial<Limits>;
  /** Once aborted, no further call is made. */
  signal?: AbortSignal;
}

/** Threads at once. Node has been seen to lock up starting a hundred together. */
const MAX_RUNNING = 8;
let running = 0;
const queue: ((go: boolean) => void)[] = [];
const cancels = new Set<() => void>();

/** For when the client is gone: no script makes another call. */
export function cancelAll(): void {
  for (const start of queue.splice(0)) start(false);
  for (const cancel of [...cancels]) cancel();
}

export async function runInSandbox(
  code: string,
  functions: Map<string, HostFunction>,
  options: Options = {}
): Promise<Outcome> {
  if (running < MAX_RUNNING) running++;
  else if (!(await new Promise<boolean>((resolve) => queue.push(resolve)))) return failed("cancelled");
  try {
    return await runOne(code, functions, options);
  } finally {
    // The place goes straight to whoever is next, so the count never dips.
    const next = queue.shift();
    if (next) next(true);
    else running--;
  }
}

const failed = (error: string): Outcome => ({ error, logs: [], refused: [], unawaited: false });

async function runOne(
  code: string,
  functions: Map<string, HostFunction>,
  { limits: overrides, signal }: Options
): Promise<Outcome> {
  const limits = { ...LIMITS, ...overrides };
  if (signal?.aborted) return failed("cancelled");

  const inFlight = new Set<Promise<void>>();
  const worker = new Worker(new URL("./engine.js", import.meta.url), {
    workerData: { code, names: [...functions.keys()], limits } satisfies Start,
    // Nothing of ours to read, and nothing written into the stdio protocol.
    env: {},
    execArgv: [],
    stdout: true,
    stderr: true,
    resourceLimits: { maxOldGenerationSizeMb: 256 },
  });
  let watchdog: NodeJS.Timeout | undefined;
  let cancel = () => {};
  let over = false;
  let cancelled = false;

  const outcome = await new Promise<Outcome>((resolve) => {
    let replies = 0;
    const rest = () => {
      clearTimeout(watchdog);
      watchdog = undefined;
    };
    const watch = () => {
      rest();
      watchdog = setTimeout(() => {
        // If this thread was the busy one, the engine's word may be waiting.
        watchdog = setTimeout(() => resolve(failed(tooLong(limits))), 50);
      }, limits.cpuMs + GRACE_MS);
    };
    const reply = (answer: Reply) => {
      if (over) return;
      replies++;
      // Already watched means still busy, and a reply is no sign of life.
      if (!watchdog) watch();
      worker.postMessage(answer);
    };
    cancel = () => {
      cancelled = true;
      resolve(failed("cancelled"));
    };
    cancels.add(cancel);
    signal?.addEventListener("abort", cancel, { once: true });
    worker.on("message", (message: FromEngine) => {
      if (over) return;
      if ("outcome" in message) return resolve(message.outcome);
      if ("waiting" in message) {
        return message.waiting === replies ? rest() : watch();
      }
      const { call: id, name, args } = message;
      const work = Promise.resolve()
        .then(() => functions.get(name)!(JSON.parse(args)))
        .then(
          (json) => reply({ id, json }),
          (err) => reply({ id, error: err instanceof Error ? err.message : String(err) })
        )
        .finally(() => inFlight.delete(work));
      inFlight.add(work);
    });
    worker.on("error", (err) => resolve(failed(`the sandbox stopped: ${err.message}`)));
    worker.on("exit", () => resolve(failed("the sandbox stopped")));
    worker.once("online", watch);
  });

  over = true;
  clearTimeout(watchdog);
  signal?.removeEventListener("abort", cancel);
  cancels.delete(cancel);
  await worker.terminate();
  // What was already asked of Plonk will happen, so the answer waits to know.
  if (!cancelled) await Promise.all(inFlight);
  return outcome;
}
