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

export async function runInSandbox(
  code: string,
  functions: Map<string, HostFunction>,
  { limits: overrides, signal }: Options = {}
): Promise<Outcome> {
  const limits = { ...LIMITS, ...overrides };
  const failed = (error: string): Outcome => ({ error, logs: [], refused: [], late: false });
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

  const outcome = await new Promise<Outcome>((resolve) => {
    let replies = 0;
    const watch = () => {
      clearTimeout(watchdog);
      watchdog = setTimeout(() => {
        // If this thread was the busy one, the engine's word may be waiting.
        watchdog = setTimeout(() => resolve(failed(tooLong(limits))), 50);
      }, limits.cpuMs + GRACE_MS);
    };
    const reply = (answer: Reply) => {
      if (over) return;
      replies++;
      watch();
      worker.postMessage(answer);
    };
    cancel = () => resolve(failed("cancelled"));
    signal?.addEventListener("abort", cancel, { once: true });
    worker.on("message", (message: FromEngine) => {
      if (over) return;
      if ("outcome" in message) return resolve(message.outcome);
      if ("waiting" in message) {
        if (message.waiting === replies) clearTimeout(watchdog);
        return;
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
  await worker.terminate();
  // What was already asked of Plonk will happen, so the answer waits to know.
  if (!signal?.aborted) await Promise.all(inFlight);
  return outcome;
}
