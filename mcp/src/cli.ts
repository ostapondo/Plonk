#!/usr/bin/env node
// `plonk` — the same loopback API the MCP tools use, from a shell.
//
// Agents reach Plonk over MCP, and the settings window covers the rest, but
// neither helps a script, a Raycast command or a Makefile. This is that gap:
// every subcommand is one HTTP call to 127.0.0.1, and nothing here holds state.
import { spawn } from "node:child_process";
import { call, INTERACTIVE_TIMEOUT_MS, processIdentityHolder, type AppRule, type State } from "./api.js";
import { options } from "./args.js";
import { CLI_NAME } from "./messages.js";
import { USAGE } from "./usage.js";
import { PACKAGE_VERSION } from "./version.js";

/** Unwinds to the top instead of calling process.exit, which on a pipe cuts
 * stdout off mid-write: `plonk state --json | jq` would get invalid JSON.
 * Letting the process end on its own flushes first. */
class Exit extends Error {
  constructor(readonly code: number) {
    super(`exit ${code}`);
  }
}

function fail(message: string): never {
  console.error(`plonk: ${message}`);
  throw new Exit(1);
}

function number(raw: string | undefined, what: string): number | undefined {
  if (raw === undefined) return undefined;
  const value = Number(raw);
  if (!Number.isInteger(value)) fail(`${what} must be a whole number, got "${raw}"`);
  return value;
}

/** Points arrive as fractions of a screen, the way every frame in this API
 * does, so a measurement can be pasted straight back into a layout. */
function fraction(raw: string, what: string): number {
  const value = Number(raw);
  if (!Number.isFinite(value) || value < 0 || value > 1) {
    fail(`${what} must be a fraction between 0 and 1, got "${raw}"`);
  }
  return value;
}

/** Prints the reply and exits non-zero when the app refused. */
function report(result: object): never {
  if ("error" in result) {
    console.error(`plonk: ${(result as { error: string }).error}`);
    throw new Exit(1);
  }
  console.log(JSON.stringify(result, null, 2));
  throw new Exit(0);
}

async function summarize(): Promise<never> {
  const state = await call<State>("/state");
  if ("error" in state) report(state);
  const lines: string[] = [];
  lines.push(`awake     ${state.awake_details.status}`);
  lines.push(`screens   ${state.screens.length}`);
  for (const screen of state.screens) {
    const set = state.screen_zone_sets[String(screen.index)];
    const zones = set === "" ? "edge snapping" : (set ?? "Halves");
    lines.push(`  ${screen.index}: ${Math.round(screen.frame.w)}x${Math.round(screen.frame.h)}  ${zones}`);
  }
  lines.push(`workspaces ${state.saved_layouts.join(", ") || "none"}`);
  lines.push(`zone sets  ${Object.keys(state.zone_sets).sort().join(", ")}`);
  if (state.excluded_apps?.length) lines.push(`excluded   ${state.excluded_apps.join(", ")}`);
  if (state.app_rules?.length) {
    const where = (rule: AppRule) =>
      rule.screen !== undefined ? ` on screen ${rule.screen}` : rule.screen_uuid ? " on a screen that is not attached" : "";
    const rules = state.app_rules.map((rule) => `${rule.app} -> zone ${rule.zone}${where(rule)}`);
    lines.push(`rules      ${rules.join(", ")}`);
  }
  lines.push(`windows   ${state.windows.length}`);
  for (const window of state.windows) {
    lines.push(`  ${window.app}${window.title ? ` — ${window.title}` : ""} [screen ${window.screen}]`);
  }
  console.log(lines.join("\n"));
  throw new Exit(0);
}

/** Runs a command with its output passed through, holding keep-awake for
 * exactly as long as it lives. The exit status is the command's own, so this
 * drops into a Makefile without changing what a failure means. */
async function awakeWhile(argv: string[]): Promise<never> {
  if (argv.length === 0) fail("awake while needs a command to run");
  const child = spawn(argv[0], argv.slice(1), { stdio: "inherit" });

  // Both listeners go on before the round trip below: a command that finishes
  // inside it — `plonk awake while echo hi` — would otherwise fire exit into
  // an empty room and hang here forever.
  const finished = new Promise<number>((resolve) => {
    child.on("error", (err) => {
      console.error(`plonk: could not run ${argv[0]}: ${err.message}`);
      resolve(1);
    });
    child.on("exit", (code, signal) => resolve(signal ? 1 : (code ?? 0)));
  });

  // No pid means the spawn failed outright. Asking for keep-awake without one
  // would hold an assertion nothing ever releases.
  if (child.pid !== undefined) {
    const started = await call("/awake", { method: "POST", body: { on: true, pid: child.pid } });
    if ("error" in started) {
      console.error(`plonk: keep-awake not held — ${(started as { error: string }).error}`);
    }
  }
  // Plonk drops the assertion itself when the process goes; waiting here only
  // makes the shell finish at the same moment.
  throw new Exit(await finished);
}

async function main(): Promise<void> {
  const argv = process.argv.slice(2);
  if (argv.length === 1 && (argv[0] === "--version" || argv[0] === "-v")) {
    console.log(PACKAGE_VERSION);
    return;
  }
  // Everything after `awake while` belongs to the command being run, flags
  // included, so it is taken verbatim rather than parsed for plonk's own.
  // Otherwise `plonk awake while cargo build --release` builds in debug.
  if (argv[0] === "awake" && argv[1] === "while") await awakeWhile(argv.slice(2));

  const { flags, rest } = options(argv);
  const [command, ...args] = rest;
  const screen = number(flags.screen, "--screen");

  switch (command) {
    case undefined:
    case "help":
    case "-h":
    case "--help":
      console.log(USAGE);
      return;

    case "ping":
      report(await call("/ping"));

    case "state":
      if (flags.json) report(await call("/state"));
      await summarize();

    case "snap": {
      const [app, zone] = args;
      if (!app || zone === undefined) fail("snap needs an app and a zone, e.g. plonk snap Safari 1 or plonk snap Slack chat");
      // A whole number travels as one, which is what every app so far
      // expects; anything else is a name, and the app says so if the set
      // has neither.
      report(await call("/layout/zone", {
        method: "POST",
        body: { app, zone: Number.isInteger(Number(zone)) ? Number(zone) : zone, screen },
      }));
    }

    case "workspaces": {
      const [action, name, newName] = args;
      if (action === "delete") {
        if (!name) fail("workspaces delete needs a name");
        report(await call("/workspaces/delete", { method: "POST", body: { name } }));
      }
      if (action === "rename") {
        if (!name || !newName) fail("workspaces rename needs the old and new names");
        report(await call("/workspaces/rename", { method: "POST", body: { from: name, to: newName } }));
      }

      if (action !== undefined) fail(`unknown workspaces command "${action}"; use delete, rename, or no subcommand`);
      const state = await call<State>("/state");
      if ("error" in state) report(state);
      console.log(state.saved_layouts.join("\n"));
      return;
    }

    case "launch":
      if (!args[0]) fail("launch needs a workspace name");
      report(await call("/workspaces/launch", {
        method: "POST",
        body: { name: args[0], screen },
        timeoutMs: 90_000,
      }));

    case "save":
      if (!args[0]) fail("save needs a name for the workspace");
      report(await call("/workspaces/save", { method: "POST", body: { name: args[0] } }));

    case "zones": {
      const [action, name, rawZones] = args;
      if (action === "delete") {
        if (!name) fail("zones delete needs a name");
        report(await call("/zones/delete", { method: "POST", body: { name } }));
      }
      if (action === "save") {
        if (!name || !rawZones) fail("zones save needs a name and a JSON array of zone rectangles");
        let zones: unknown;
        try {
          zones = JSON.parse(rawZones);
        } catch {
          fail("zones save needs valid JSON, e.g. '[{\"x\":0,\"y\":0,\"w\":0.5,\"h\":1}]'");
        }
        if (!Array.isArray(zones)) fail("zones save expects a JSON array of zone rectangles");
        report(await call("/zones/save", {
          method: "POST",
          body: {
            name,
            zones,
            screen: flags.screen !== undefined ? screen : undefined,
            gap: number(flags.gap, "--gap"),
          },
        }));
      }
      if (!action) fail("zones needs a set name, 'save <name> <json>', 'delete <name>', or 'edge'");
      report(await call("/zones/assign", { method: "POST", body: { screen: screen ?? 0, name: action } }));
    }

    case "update": {
      const action = args[0] ?? "state";
      if (action === "state") report(await call("/update/state"));
      if (action === "check") report(await call("/update/check", { method: "POST" }));
      if (action === "install") report(await call("/update/install", { method: "POST" }));
      fail(`unknown update command "${action}"; use state, check, or install`);
    }

    case "awake": {
      // `while` is handled before flags are parsed; anything else must be on/off.
      if (args[0] !== "on" && args[0] !== "off") fail("awake needs 'on', 'off' or 'while <command>'");
      report(await call("/awake", {
        method: "POST",
        body: {
          on: args[0] === "on",
          minutes: number(flags.minutes, "--minutes"),
          until: flags.until,
          pid: number(flags.pid, "--pid"),
        },
      }));
    }

    case "measure": {
      // With no point named there is nobody to ask but the user, so the ruler
      // goes on screen and this waits for them.
      const [x, y] = args;
      const interactive = x === undefined || y === undefined;
      report(await call("/ruler/measure", {
        method: "POST",
        body: interactive
          ? { interactive: true }
          : {
              screen,
              point: { x: fraction(x, "x"), y: fraction(y, "y") },
              tolerance: number(flags.tolerance, "--tolerance"),
            },
        timeoutMs: interactive ? INTERACTIVE_TIMEOUT_MS : 30_000,
      }));
    }

    case "text": {
      const result = await call<{ text?: string }>("/shot/text", {
        method: "POST",
        body: { mode: flags.mode ?? "region", path: flags.path },
        timeoutMs: INTERACTIVE_TIMEOUT_MS,
      });
      if ("error" in result) report(result);
      // Bare text, so it can be piped.
      console.log(result.text ?? "");
      return;
    }

    case "shot":
      report(await call("/shot/capture", {
        method: "POST",
        body: { mode: flags.mode ?? "region", path: flags.path },
        timeoutMs: INTERACTIVE_TIMEOUT_MS,
      }));

    default:
      fail(`unknown command "${command}"\n\n${USAGE}`);
  }
}

// Named so the app can attribute the calls, and so "only the active agent
// controls" can be pointed at the shell like anything else.
processIdentityHolder().identity = { name: CLI_NAME, version: PACKAGE_VERSION, pid: process.pid };
try {
  await main();
} catch (err) {
  if (!(err instanceof Exit)) throw err;
  process.exitCode = err.code;
}
