// Code mode, after Cloudflare's: instead of describing every tool to the model
// on every turn, offer one that runs a script against all of them. The list
// costs a fraction of the tokens, and a script can read the state, pick out
// what matters and act on it without any of that passing through the model.
import type { McpServer } from "@modelcontextprotocol/sdk/server/mcp.js";
import type { CallToolResult } from "@modelcontextprotocol/sdk/types.js";
import { z } from "zod";
import type { PlonkTool } from "../registry.js";
import { SHARED, signature } from "./declarations.js";
import { runInSandbox, type HostFunction } from "./sandbox.js";

/** Quits and replaces the app, so it stays a tool a client can ask about by name. */
const DIRECT = new Set(["install_update"]);
/** Older names for the workspace functions; there is no older script to serve. */
const LEGACY = new Set(["save_layout", "apply_saved_layout", "delete_layout"]);

const MAX_IMAGES = 4;

/** Worth no mention after a failure: running them again changes nothing. */
const READS = new Set(["get_state", "measure_screen", "extract_text", "check_for_update"]);

/** Words that say nothing about which function is meant. */
const FILLER = new Set(["how", "the", "and", "for", "what", "with", "this", "that", "from", "plonk"]);

type Content = CallToolResult["content"][number];

export function registerCodeMode(server: McpServer, all: PlonkTool[]): void {
  const functions = all.filter((tool) => !DIRECT.has(tool.name) && !LEGACY.has(tool.name));

  server.registerTool(
    "search_api",
    {
      description:
        "Look up Plonk functions before using them in run_code: what each does, every parameter, and the shape it returns. Read-only and instant. Skip it when the signatures in run_code are enough.",
      inputSchema: {
        query: z
          .string()
          .describe("Function names or words to look for, e.g. 'get_state snap_window' or 'zone gap'. Empty lists every function"),
      },
      annotations: { readOnlyHint: true, openWorldHint: false },
    },
    async ({ query }) => ({ content: [{ type: "text", text: search(functions, query) }] })
  );

  server.registerTool(
    "run_code",
    {
      description: describe(functions),
      inputSchema: {
        code: z.string().describe("Body of an async JavaScript function; `return` the answer"),
      },
      // One hint for everything it can do, so it has to be the cautious one.
      annotations: { readOnlyHint: false, destructiveHint: true, openWorldHint: false },
    },
    async ({ code }, { signal }) => runCode(functions, code, signal)
  );

  for (const tool of all.filter((tool) => DIRECT.has(tool.name))) {
    server.registerTool(
      tool.name,
      {
        description: tool.description,
        inputSchema: tool.shape,
        annotations: { readOnlyHint: false, destructiveHint: true, openWorldHint: true },
      },
      tool.handler as never
    );
  }
}

function describe(functions: PlonkTool[]): string {
  return `Control the user's Mac through Plonk: arrange windows, snap them into zones, save and launch workspaces, take and mark up screenshots, read text off the screen, measure it, keep the Mac awake. Runs JavaScript in a sandbox that has only the \`plonk\` functions below and console.log; no network, files or imports.

Do the whole task in one script: read the state, act on it, return only what you need, not all of get_state. Every function is async, takes one object and throws when Plonk refuses. apply_layout and launch_workspace report each app in \`results\` instead, so check \`ok\` there. Frames are fractions 0..1 of a screen's visible area, origin top-left. Screenshots are attached to the result as images, so look at one before annotating it. Modes region and window wait for the user to select; screen and app do not. A screen is its index, 0 the primary, and defaults to the one the window is on. Delete or replace something the user saved only if they asked.

const {windows} = await plonk.get_state();
const w = windows.find(w => w.app === "Safari");
if (w) return await plonk.apply_layout({items: [{app: w.app, screen: w.screen, frame: {x: 0, y: 0, w: 0.6, h: 1}}]});

${SHARED};
get_state gives {screens: {index}[], windows: {app, title, screen, minimized, fraction?: Frame}[], zone_sets, screen_zone_sets, workspaces, app_rules, awake, agents, disabled_features, …}.
search_api explains any of these:
${functions.map((tool) => signature(tool)).join("\n")}`;
}

function document(tool: PlonkTool): string {
  return `/** ${tool.description} */\n${signature(tool, true)}`;
}

export function search(functions: PlonkTool[], query: string): string {
  const words = (query.toLowerCase().match(/[a-z_]{3,}/g) ?? []).filter((word) => !FILLER.has(word));
  const named = functions.filter((tool) => words.includes(tool.name));
  const scored = functions
    .filter((tool) => !named.includes(tool))
    .map((tool) => {
      const about = document(tool).toLowerCase();
      const score = words.reduce(
        (sum, word) => sum + (tool.name.includes(word) ? 3 : 0) + (new RegExp(`\\b${word}`).test(about) ? 1 : 0),
        0
      );
      return { tool, score };
    })
    .filter(({ score }) => score > 0)
    .sort((a, b) => b.score - a.score)
    .map(({ tool }) => tool);
  // Asked for by name means those and no others.
  const found = named.length > 0 ? named : scored.slice(0, 3);
  if (found.length > 0) return `${SHARED};\n\n${found.map(document).join("\n\n")}`;
  const list = functions.map((tool) => `${tool.name}: ${tool.description.split(/(?<=\.)\s/)[0]}`).join("\n");
  return words.length > 0 ? `Nothing matches "${query}". Every function:\n${list}` : list;
}

async function runCode(functions: PlonkTool[], code: string, signal: AbortSignal): Promise<CallToolResult> {
  const images: Content[] = [];
  const done = new Map<string, number>();
  let dropped = 0;

  const bind = (tool: PlonkTool): HostFunction => async (args) => {
    const parsed = z.strictObject(tool.shape).safeParse(args);
    if (!parsed.success) throw new Error(`plonk.${tool.name}: ${z.prettifyError(parsed.error)}`);
    const reply = await tool.handler(parsed.data as never);
    const text = reply.content.find((part) => part.type === "text")?.text ?? "null";
    if (reply.isError) throw new Error(`plonk.${tool.name}: ${JSON.parse(text).error}`);
    if (!READS.has(tool.name)) done.set(tool.name, (done.get(tool.name) ?? 0) + 1);
    for (const part of reply.content) {
      if (part.type !== "image") continue;
      if (images.length < MAX_IMAGES) images.push(part);
      else dropped++;
    }
    return text;
  };

  const { json, error, logs, refused, unawaited } = await runInSandbox(
    code,
    new Map(functions.map((tool) => [tool.name, bind(tool)])),
    { signal }
  );
  const parts: string[] = [];
  if (error !== undefined) parts.push(`Error: ${error}`);
  else if (json !== undefined) parts.push(json);
  else if (logs.length === 0) parts.push("Finished; the code returned nothing.");
  const unsaid = refused.filter((refusal) => !error?.includes(refusal));
  if (unsaid.length > 0) parts.push(`${unawaited ? "Failed without being awaited; await every call" : "Refused"}:`);
  parts.push(...unsaid.slice(0, 5));
  if (unsaid.length > 5) parts.push(`and ${unsaid.length - 5} more`);
  // Nothing is rolled back, so say what already happened before a retry repeats it.
  if ((error !== undefined || unawaited) && done.size > 0) {
    const counted = [...done].map(([name, count]) => (count > 1 ? `${name} x${count}` : name));
    parts.push(`Already done, not undone: ${counted.join(", ")}`);
  }
  if (dropped > 0) parts.push(`${dropped} more images were left out; read them from their 'path'.`);
  if (logs.length > 0) parts.push(`Logs:\n${logs.join("\n")}`);
  return {
    content: [{ type: "text", text: parts.join("\n") }, ...images],
    ...(error !== undefined || unawaited ? { isError: true } : {}),
  };
}
