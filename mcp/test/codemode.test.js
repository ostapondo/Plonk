import { test } from "node:test";
import assert from "node:assert/strict";
import { cancelAll, runInSandbox } from "../dist/codemode/sandbox.js";

async function run(code, functions = {}, limits = {}, signal = undefined) {
  const json = ([name, fn]) => [name, async (args) => JSON.stringify((await fn(args)) ?? null)];
  const outcome = await runInSandbox(code, new Map(Object.entries(functions).map(json)), { limits, signal });
  return { ...outcome, value: outcome.json && JSON.parse(outcome.json) };
}

test("a script calls functions and returns what it picked out", async () => {
  const seen = [];
  const outcome = await run(
    `const {windows} = await plonk.get_state();
     await plonk.snap_window({app: windows[1].app, zone: 2});
     console.log("moved", windows[1]);
     return windows.length;`,
    {
      get_state: async () => ({ windows: [{ app: "A" }, { app: "B" }] }),
      snap_window: async (args) => void seen.push(args),
    }
  );
  assert.equal(outcome.value, 2);
  assert.deepEqual(outcome.logs, ['moved {"app":"B"}']);
  assert.deepEqual(seen, [{ app: "B", zone: 2 }]);
});

test("the forms a model sends all return their answer", async () => {
  for (const code of [
    "return 7",
    "async () => { return 7; }",
    "() => 7;",
    "async () => ({a: 7}).a",
    "async function main() { return 7 }",
    "(async () => { return 7 })();",
    "```js\nreturn 7;\n```",
    "```js\r\nreturn 7;\r\n```",
    "Here it is:\n```\nreturn 7\n```",
    "async (plonk) => { return await plonk.seven() }",
    "return 7 // the answer",
    "function a() { return 3 }\nfunction b() { return 4 }\nreturn a() + b()",
    "const f = () => 7;\nreturn f()",
    "await plonk.seven()",
  ]) {
    assert.equal((await run(code, { seven: async () => 7 })).value, 7, code);
  }
});

// The reason QuickJS is here at all. Anything on this list turning up means a
// script can read files or reach the network as the user.
test("nothing of Node is reachable from a script", async () => {
  const names = [
    "process", "require", "module", "fetch", "WebSocket", "XMLHttpRequest", "Buffer", "global", "setTimeout",
    "WebAssembly", "Deno", "Bun", "navigator", "std", "os", "__call", "__log", "__lost", "__done",
  ];
  const { value } = await run(`return ${JSON.stringify(names)}.filter(n => n in globalThis)`);
  assert.deepEqual(value, []);
  for (const escape of [
    `return this.constructor.constructor("return typeof process")()`,
    `return plonk.f.constructor("return typeof process")()`,
    `return (await plonk.f()).constructor.constructor("return typeof process")()`,
    `return (() => {}).constructor("return typeof require")()`,
    `try { await plonk.fail() } catch (e) { return e.constructor.constructor("return typeof process")() }`,
  ]) {
    const outcome = await run(escape, { f: async () => ({}), fail: async () => { throw new Error("no"); } });
    // An AsyncFunction constructor answers with a promise, an ordinary one with the word.
    assert.equal(outcome.value ?? outcome.error, "undefined", escape);
  }
  assert.match((await run(`return await import("node:fs")`)).error, /./);
});

test("an endless loop is stopped, before and after a call", async () => {
  const limits = { cpuMs: 200 };
  assert.match((await run("for (;;) {}", {}, limits)).error, /stopped after 0.2s/);
  assert.match((await run("await plonk.f(); for (;;) {}", { f: async () => 1 }, limits)).error, /stopped after/);
  assert.match((await run("for (;;) await null", {}, limits)).error, /stopped after/);
});

test("waiting for Plonk is not counted as computing", async () => {
  const slow = () => new Promise((resolve) => setTimeout(() => resolve("done"), 400));
  assert.equal((await run("return await plonk.f()", { f: slow }, { cpuMs: 200 })).value, "done");
});

test("running out of memory or stack ends that run and no other", async () => {
  assert.match((await run("const a = []; for (;;) a.push('x'.repeat(1e6) + a.length)", {}, { memoryPages: 512 })).error, /memory|stopped/i);
  assert.match((await run("const f = () => f() + 1; return f()")).error, /stack/);
  assert.equal((await run("return 1")).value, 1);
});

test("a promise that never settles is reported, not waited for", async () => {
  assert.match((await run("await new Promise(() => {})")).error, /never finishes/);
});

test("calls run at once with Promise.all, and unawaited ones are waited for", async () => {
  let finished = 0;
  const f = async ({ n }) => { await new Promise((r) => setTimeout(r, 10)); finished++; return n; };
  assert.deepEqual((await run("return await Promise.all([1,2,3].map(n => plonk.f({n})))", { f })).value, [1, 2, 3]);
  await run("plonk.f({n: 1}); return 1", { f });
  assert.equal(finished, 4);
});

test("a run makes a limited number of calls", async () => {
  const outcome = await run("for (;;) await plonk.f()", { f: async () => 1 }, { calls: 5 });
  assert.match(outcome.error, /more than 5 calls/);
});

test("an error names the kind and the line of a mistake", async () => {
  assert.match((await run("const a = 1;\nconst b = ;\nreturn a")).error, /SyntaxError.*line 2/);
  assert.match((await run("const a = 1;\nnope()")).error, /ReferenceError: .*nope.* \(line 2\)/);
  assert.match((await run("return await plonk.missing()")).error, /TypeError/);
  assert.match((await run("const a = {}; a.a = a; return a")).error, /circular/i);
});

test("two runs at the same time do not mix", async () => {
  const f = (tag) => async () => { await new Promise((r) => setTimeout(r, 5)); return tag; };
  const [a, b] = await Promise.all([run("return await plonk.f()", { f: f("a") }), run("return await plonk.f()", { f: f("b") })]);
  assert.deepEqual([a.value, b.value], ["a", "b"]);
});

// These loop inside the engine without asking whether to stop, so only ending
// the thread ends them, and the rest of the server has to go on meanwhile.
test("a built-in that never yields is ended, and nothing else waits for it", async () => {
  const stuck = Promise.all(
    ["[].indexOf.call({length: 2 ** 53 - 1}, 1)", "new Array(4294967295).indexOf(1)"].map((code) =>
      run(`return ${code}`, {}, { cpuMs: 200 })
    )
  );
  const began = Date.now();
  assert.equal((await run("return 1")).value, 1);
  assert.ok(Date.now() - began < 1_000);
  for (const { error } of await stuck) assert.match(error, /stopped after 0.2s/);
});

test("cancelling stops the calls", async () => {
  const cancel = new AbortController();
  let calls = 0;
  const f = async () => { if (++calls === 3) cancel.abort(); await new Promise((r) => setTimeout(r, 5)); };
  const outcome = await run("for (let i = 0; i < 50; i++) await plonk.f()", { f }, {}, cancel.signal);
  await new Promise((r) => setTimeout(r, 100));
  assert.equal(outcome.error, "cancelled");
  assert.equal(calls, 3);
  assert.equal((await run("await plonk.f()", { f }, {}, cancel.signal)).error, "cancelled");
  assert.equal(calls, 3);
});

test("a refusal nobody awaited is still told", async () => {
  const f = async () => { throw new Error("switched off"); };
  const forgotten = await run("[1, 2].forEach(async () => { await plonk.f() }); return 'done'", { f });
  assert.deepEqual([forgotten.value, forgotten.refused, forgotten.unawaited], ["done", ["switched off"], true]);
  for (const code of [
    "[1].forEach(async () => { await plonk.typo() }); return 'done'",
    "[1].forEach(async (w) => { w.frame.x }); return 'done'",
    "Array.from({length: 150}).forEach(async () => { await plonk.ok() }); return 'done'",
    "[1].forEach(async () => { await plonk.ok({s: 'x'.repeat(3e5)}) }); return 'done'",
  ]) {
    const lost = await run(code, { ok: async () => 1 });
    assert.equal(lost.refused.length, 1, code);
    assert.equal(lost.unawaited, true, code);
  }
  const kept = "const jobs = []; [1].forEach(() => jobs.push(plonk.f())); [2].forEach((i) => jobs[i] = plonk.f());" +
    "for (const job of jobs) try { await job } catch {} return 1";
  assert.equal((await run(kept, { f })).unawaited, false);
  const main = "async function main() { await plonk.f(); return 7 }\nmain();";
  assert.match((await run(main, { f })).error, /switched off/);
  assert.equal((await run(main, { f: async () => 1 })).value, 7);
  const handled = await run("try { await plonk.f() } catch { return 'handled' }", { f });
  assert.deepEqual([handled.value, handled.refused.length, handled.unawaited], ["handled", 1, false]);
});

test("what a script sends out is bounded", async () => {
  const seen = [];
  const big = await run("await plonk.f({s: 'x'.repeat(3e5)})", { f: async (args) => void seen.push(args) });
  assert.match(big.error, /arguments over 256000 characters/);
  assert.deepEqual(seen, []);
  assert.ok((await run("for (;;) console.log('')", {}, { cpuMs: 200 })).logs.length < 10_000);
  assert.ok((await run("throw new Error('x'.repeat(1e6))")).error.length < 2_100);
  const forged = await runInSandbox("JSON.stringify = () => '['.repeat(5e6); return 1", new Map());
  assert.ok(forged.json.length < 25_000);
});

test("logging never ends a script", async () => {
  const outcome = await run("const a = {}; a.a = a; console.log(a, 1n); console.debug('x'); return 1");
  assert.equal(outcome.value, 1);
});

test("built-ins that overrun count towards the limit even when they end", async () => {
  const slow = "for (let i = 0; i < 30; i++) { await plonk.f(); new Array(6e7).indexOf(1) } return 1";
  assert.match((await run(slow, { f: async () => 1 }, { cpuMs: 300 })).error, /stopped after/);
});

test("many runs at once take turns, and all can be cancelled", async () => {
  const many = await Promise.all(Array.from({ length: 40 }, (_, i) => run(`return ${i}`)));
  assert.deepEqual(many.map((o) => o.value), Array.from({ length: 40 }, (_, i) => i));
  const f = () => new Promise((resolve) => setTimeout(resolve, 5));
  const going = run("for (;;) await plonk.f()", { f });
  await new Promise((resolve) => setTimeout(resolve, 100));
  let calls = 0;
  const counted = async () => { calls++; await f(); };
  const more = Array.from({ length: 12 }, () => run("for (let i = 0; i < 50; i++) await plonk.f()", { f: counted }));
  await new Promise((resolve) => setTimeout(resolve, 100));
  cancelAll();
  const before = calls;
  for (const { error } of await Promise.all([going, ...more])) assert.equal(error, "cancelled");
  assert.equal(calls, before);
  assert.equal((await run("return 1")).value, 1);
});
