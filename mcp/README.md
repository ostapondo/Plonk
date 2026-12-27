# plonk-mcp
[![Indexed on TensorBlock MCP Index](https://mcp-index.tensorblock.co/v1/servers/github-ostapondo-plonk-c0679cee/badge.svg)](https://www.tensorblock.co/mcp/servers/github-ostapondo-plonk-c0679cee)


The MCP server for [Plonk](https://github.com/ostapondo/plonk), a macOS menu bar
app with zones, workspaces, screenshots, on-device text recognition, a ruler and
keep-awake. It lets an agent work the desk: apply layouts across monitors, save
and relaunch workspaces, snap windows into zones, keep the screen awake, take and
annotate screenshots, and read text off the screen without uploading a pixel.

> browser on the left 60%, terminal top right, notes bottom right
>
> save that as a workspace called "review"
>
> screenshot the screen and tell me what looks off

## This package is only half of it

`plonk-mcp` is a thin bridge. The app does the work, and without it every tool
call returns "Plonk menu bar app is not running". Install it first — macOS 15+:

```sh
brew install --cask ostapondo/plonk/plonk
```

Launch it, grant Accessibility when asked, and relaunch once so macOS picks the
grant up. Screen Recording is asked for separately, the first time you capture.

## Then point an agent at it

Node 18+.

```sh
claude mcp add plonk -- npx -y plonk-mcp   # Claude Code
codex mcp add plonk -- npx -y plonk-mcp    # Codex CLI
```

Any MCP client works the same way — give it `npx -y plonk-mcp` as a stdio
server. One-pagers for
[Cursor](https://github.com/ostapondo/plonk/blob/main/docs/clients/cursor.md),
[Zed](https://github.com/ostapondo/plonk/blob/main/docs/clients/zed.md) and
[Cline](https://github.com/ostapondo/plonk/blob/main/docs/clients/cline.md).

A client that cannot spawn a process connects over HTTP instead:
`npx -y plonk-mcp --http` serves Streamable HTTP at
`http://127.0.0.1:43918/mcp` (loopback only, `--port` to change). Requests to
it carry the same token as the app's own API — send the contents of
`~/Library/Application Support/Plonk/token` as an `X-Plonk-Token` header. The
stdio transport reads that file itself and needs no configuration.

Several clients may be connected at once. Set `PLONK_AGENT_NAME` in a client's
config to tell two sessions of the same client apart.

## What the agent sees

The server works in code mode, a pattern
[Cloudflare described](https://blog.cloudflare.com/code-mode-mcp/): the agent
writes a short script instead of calling one tool after another. A client loads
three tools, about 1,400 tokens where twenty-two tools took 8,300.

| Tool | |
| --- | --- |
| `run_code` | Runs JavaScript that calls the functions below as `plonk.<name>()` |
| `search_api` | Explains a function: its parameters and what it returns. Changes nothing |
| `install_update` | Installs a newer release. It quits Plonk, so it is never part of a script |

```js
const {windows} = await plonk.get_state();
const items = windows.filter(w => w.app === "Safari")
  .map(w => ({app: w.app, title: w.title, screen: 0, frame: {x: 0, y: 0, w: 0.6, h: 1}}));
return await plonk.apply_layout({items});
```

Only what the script returns reaches the model, so reading the whole desk costs
nothing until some of it is needed. Screenshots come back as images. A script
runs in a sandbox with no files, network or imports; [SECURITY.md](https://github.com/ostapondo/plonk/blob/main/SECURITY.md) says
what that covers.

### One tool per function

Some clients allow, deny or hook tools by name. For those, start the server with
`--tools`, or set `PLONK_MCP_MODE=tools`, and every function is a tool again:

```sh
claude mcp add plonk -- npx -y plonk-mcp --tools
```

The Claude Code plugin starts the server with fixed arguments, so set
`PLONK_MCP_MODE=tools` in the environment you start Claude Code from. The
`.mcpb` bundle has no such setting; add the server to Claude Desktop by hand.

A rule that denied a Plonk tool by name matches nothing in code mode, because
the call goes through `run_code`.

## Functions

| | |
| --- | --- |
| `get_state` | Monitors, every open window and where it sits, zone sets, saved workspaces, awake status |
| `apply_layout` · `snap_window` | Place windows by fraction of a screen, or drop one into a zone by number or by name |
| `save_workspace` · `launch_workspace` · `delete_workspace` | Named desktops that reopen their apps and restore every window |
| `save_zone_set` · `assign_zone_set` · `delete_zone_set` | Snap zones, assigned per monitor |
| `set_app_rule` · `clear_app_rule` | Where an app's new windows open: a zone, and optionally a monitor |
| `set_awake` | Keep the Mac awake, optionally time-limited, optionally also holding your chat status at available |
| `take_screenshot` · `annotate_screenshot` | Capture, mark up, hand the image back — `mode: "app"` photographs one named window even when it is buried, without raising it |
| `extract_text` | Read the words off the screen, with a box per line in the same coordinates `annotate_screenshot` draws in |
| `measure_screen` | How far a point can travel each way before it meets an edge, or the distance between two points, in points and pixels |
| `select_agent` | Make an agent the active one, optionally the only one allowed to control |
| `check_for_update` | Ask GitHub for a newer release |

`save_layout`, `apply_saved_layout` and `delete_layout` are older names for the
workspace functions, offered only with `--tools`.

Frames are fractions `0..1` of a monitor's visible area with the origin at the
top left, so the left 60% is `{x: 0, y: 0, w: 0.6, h: 1}`.

## Where things run

The server talks to the app over loopback HTTP on `127.0.0.1:43917` and nowhere
else. No account, no cloud, no telemetry. It depends on the official MCP
SDK, zod, and the QuickJS engine that runs scripts.

The app gates that API on a token it writes to
`~/Library/Application Support/Plonk/token`. This server reads the file itself,
so there is nothing to configure — but it does have to run as the same user
Plonk is running as.

MIT. Source, screenshots and the rest of the documentation are in the
[repository](https://github.com/ostapondo/plonk).
