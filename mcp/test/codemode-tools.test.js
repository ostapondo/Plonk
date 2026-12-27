import { test } from "node:test";
import assert from "node:assert/strict";
import { Client } from "@modelcontextprotocol/sdk/client/index.js";
import { InMemoryTransport } from "@modelcontextprotocol/sdk/inMemory.js";
import { McpServer } from "@modelcontextprotocol/sdk/server/mcp.js";
import { z } from "zod";
import { agentIdentityName, runWithIdentity, text } from "../dist/api.js";
import { signature } from "../dist/codemode/declarations.js";
import { RETURNS } from "../dist/codemode/returns.js";
import { registerCodeMode } from "../dist/codemode/tools.js";
import { createPlonkServer, modeFrom } from "../dist/factory.js";
import { frameSchema } from "../dist/schemas.js";

async function connect(server) {
  const [ours, theirs] = InMemoryTransport.createLinkedPair();
  const client = new Client({ name: "test", version: "1" });
  await Promise.all([server.connect(ours), client.connect(theirs)]);
  return client;
}

const tool = (name, shape, handler) => ({ name, description: `Does ${name}. More about it.`, shape, handler });
const image = { type: "image", data: "aGk=", mimeType: "image/png" };
const FAKES = [
  tool("get_state", {}, async () => text({ windows: [{ app: "Safari" }], rev: "x".repeat(40_000) })),
  tool("snap_window", { app: z.string(), zone: z.number().default(1) }, async (args) => text({ ok: true, ...args })),
  tool("take_screenshot", {}, async () => ({ content: [...text({ ok: true, path: "/a.png" }).content, image] })),
  tool("refuse", {}, async () => text({ error: "zones is switched off" })),
  tool("who", {}, async () => { await new Promise((r) => setTimeout(r, 5)); return text({ name: agentIdentityName() }); }),
  tool("install_update", {}, async () => text({ ok: true })),
  tool("save_layout", {}, async () => text({ ok: true })),
];

async function fake() {
  const server = new McpServer({ name: "fake", version: "1" });
  registerCodeMode(server, FAKES);
  const client = await connect(server);
  const run = (code) => client.callTool({ name: "run_code", arguments: { code } });
  return { client, run };
}

test("code mode offers three tools, and installing an update stays one of its own", async () => {
  const { tools } = await (await connect(createPlonkServer("code"))).listTools();
  assert.deepEqual(tools.map((t) => t.name), ["search_api", "run_code", "install_update"]);
  assert.equal(tools[0].annotations.readOnlyHint, true);
  assert.equal(tools[1].annotations.destructiveHint, true);
});

// The point of it. Growing past this is a decision, not an accident.
test("the tool list stays small", async () => {
  const { tools } = await (await connect(createPlonkServer("code"))).listTools();
  const size = JSON.stringify(tools).length;
  assert.ok(size < 6_500, `${size} characters`);
});

test("--tools still offers every function by name", async () => {
  assert.equal(modeFrom([], {}), "code");
  assert.equal(modeFrom(["--http", "--tools"], {}), "tools");
  assert.equal(modeFrom([], { PLONK_MCP_MODE: "tools" }), "tools");
  const { tools } = await (await connect(createPlonkServer("tools"))).listTools();
  const names = tools.map((t) => t.name);
  assert.equal(names.length, 22);
  const offered = (await connect(createPlonkServer("code"))).listTools().then((r) => r.tools[1].description);
  const missing = [];
  for (const name of names) if (!(await offered).includes(`\n${name}(`)) missing.push(name);
  assert.deepEqual(missing, ["save_layout", "apply_saved_layout", "delete_layout", "install_update"]);
  // Every one that is offered says what it returns.
  assert.deepEqual(names.filter((name) => !missing.includes(name)).sort(), Object.keys(RETURNS).sort());
});

test("only what the script returns comes back", async () => {
  const { run } = await fake();
  const reply = await run("const {windows} = await plonk.get_state(); return windows[0].app");
  assert.deepEqual(reply.content, [{ type: "text", text: '"Safari"' }]);
  assert.match((await run("return await plonk.get_state()")).content[0].text, /--- cut at 24000 of \d+ characters/);
  assert.match((await run("const done = await plonk.snap_window({app: 'A'});")).content[0].text, /returned nothing/);
});

test("arguments are checked the way a tool call's are, and typos are refused", async () => {
  const { run } = await fake();
  assert.equal((await run("return await plonk.snap_window({app: 'A'})")).content[0].text, '{"ok":true,"app":"A","zone":1}');
  const typo = await run("return await plonk.snap_window({app: 'A', zoen: 2})");
  assert.equal(typo.isError, true);
  assert.match(typo.content[0].text, /plonk\.snap_window: .*zoen/s);
});

test("a refusal throws, and the reply says what had already happened", async () => {
  const { run } = await fake();
  const reply = await run("await plonk.snap_window({app: 'A'}); await plonk.refuse(); return 1");
  assert.equal(reply.isError, true);
  assert.match(reply.content[0].text, /plonk\.refuse: zones is switched off\nAlready done, not undone: snap_window/);
  const handled = await run("await plonk.get_state(); try { await plonk.refuse() } catch { return 'handled' }");
  assert.equal(handled.isError, undefined);
  assert.equal(handled.content[0].text, '"handled"\nRefused:\nplonk.refuse: zones is switched off');
  const forgotten = await run("plonk.refuse(); return 'done'");
  assert.equal(forgotten.isError, true);
  assert.match(forgotten.content[0].text, /"done"\nRefused after the code returned; await every call:/);
  const long = await run("await plonk.snap_window({app: 'A'}); await plonk.snap_window({app: 'A'}); throw new Error('x'.repeat(30000))");
  assert.match(long.content[0].text, /Already done, not undone: snap_window x2/);
});

test("pictures are attached without passing through the script, up to a limit", async () => {
  const { run } = await fake();
  const one = await run("return (await plonk.take_screenshot()).path");
  assert.deepEqual(one.content, [{ type: "text", text: '"/a.png"' }, image]);
  const many = await run("for (let i = 0; i < 6; i++) await plonk.take_screenshot()");
  assert.equal(many.content.length, 5);
  assert.match(many.content[0].text, /2 more images were left out/);
});

test("a script cannot reach what is kept out of it", async () => {
  const { run } = await fake();
  assert.equal((await run("return Object.keys(plonk)")).content[0].text, '["get_state","snap_window","take_screenshot","refuse","who"]');
  assert.match((await run("await plonk.install_update()")).content[0].text, /plonk\.install_update does not exist in a script/);
});

// Over HTTP one process serves several clients, and the app decides who may
// move windows by the name on each request.
test("each session's calls carry its own name", async () => {
  const names = ["one", "two"].map((name) =>
    runWithIdentity({ identity: { name, version: "1", pid: 1 } }, async () => {
      const { run } = await fake();
      return (await run("await plonk.who(); return (await plonk.who()).name")).content[0].text;
    })
  );
  assert.deepEqual(await Promise.all(names), ['"one"', '"two"']);
});

test("search explains the functions named, or the closest ones", async () => {
  const { client } = await fake();
  const search = async (query) => (await client.callTool({ name: "search_api", arguments: { query } })).content[0].text;
  assert.match(await search("snap_window"), /Does snap_window\..*snap_window\(args: \{app: string, zone\?: number = 1\}\)/s);
  assert.doesNotMatch(await search("snap_window"), /take_screenshot/);
  assert.match(await search("screenshot"), /take_screenshot\(\)/);
  assert.match(await search("quux"), /Nothing matches "quux"/);
  assert.equal((await search("")).split("\n").length, 5);
});

test("a schema becomes the TypeScript a model reads", () => {
  const shape = {
    app: z.string().describe("Which app"),
    mode: z.enum(["a", "b"]).default("a"),
    zone: z.union([z.number().int(), z.string()]),
    items: z.array(z.object({ frame: frameSchema, tags: z.array(z.union([z.string(), z.number()])).optional() })),
    gap: z.number().nullable().optional(),
  };
  const it = tool("f", shape);
  assert.equal(
    signature(it),
    'f(args: {app: string, mode?: "a" | "b" = "a", zone: number | string, items: {frame: Frame, tags?: (string | number)[]}[], gap?: number | null})'
  );
  assert.match(signature(it, true), /app: string \/\* Which app \*\//);
});
