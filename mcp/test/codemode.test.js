import { test } from "node:test";
import assert from "node:assert/strict";
import { LIMITS, runInSandbox } from "../dist/codemode/sandbox.js";

const run = (code, functions = {}, limits = {}) =>
  runInSandbox(code, new Map(Object.entries(functions)), { ...LIMITS, ...limits });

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
  assert.deepEqual(outcome, { value: 2, logs: ['moved {"app":"B"}'] });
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
    "WebAssembly", "Deno", "Bun", "navigator", "std", "os", "__call", "__log", "__done",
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
  assert.match((await run("nope()")).error, /ReferenceError: .*nope/);
  assert.match((await run("return await plonk.missing()")).error, /TypeError/);
  assert.match((await run("const a = {}; a.a = a; return a")).error, /circular/i);
});

test("two runs at the same time do not mix", async () => {
  const f = (tag) => async () => { await new Promise((r) => setTimeout(r, 5)); return tag; };
  const [a, b] = await Promise.all([run("return await plonk.f()", { f: f("a") }), run("return await plonk.f()", { f: f("b") })]);
  assert.deepEqual([a.value, b.value], ["a", "b"]);
});
