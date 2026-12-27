# For agents

Plonk exposes the same native toolbox over MCP, so an agent can read and arrange
the desk, save the result, keep the Mac awake, capture or measure the screen and
read its words — without a screenshot round trip for anything that is really
just text.

Frames are fractions of a monitor's visible area, origin top-left — which is why
"left 60%" is just `{x: 0, y: 0, w: 0.6, h: 1}`.

<p align="center">
  <img src="agent-desk.svg" alt="A sentence typed to an agent becomes a desk: the browser takes the left 0.6 of the screen, the terminal the top right and the notes the bottom right, and the result is saved as a workspace called review" width="720">
</p>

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
runs in a sandbox with no files, network or imports; [SECURITY.md](../SECURITY.md) says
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

## The functions

| Function | |
| --- | --- |
| `get_state` | Monitors, every open window and where it sits, zone sets, saved workspaces, awake status |
| `apply_layout` | Place any set of windows, across any number of monitors, in one call |
| `save_workspace` · `launch_workspace` · `delete_workspace` | Named desktops, launched from nothing |
| `snap_window` | Drop a window into a zone, by its number or by the name the set gives it |
| `save_zone_set` · `assign_zone_set` · `delete_zone_set` | Snap zones, per monitor |
| `set_app_rule` · `clear_app_rule` | Where an app's new windows open: a zone, and if it matters a monitor |
| `set_awake` | Keep the Mac awake — for N minutes, until a time, or until a process exits — and with `available`, reset the idle timer too so chat apps do not show Away |
| `take_screenshot` · `annotate_screenshot` | Capture, mark up, hand the image back — `mode: "app"` photographs one named window even when it is buried, without raising it |
| `extract_text` | Read the words off the screen and hand back text, with a box for every line in the same coordinates `annotate_screenshot` draws in |
| `measure_screen` | How far a point can go each way before it meets an edge, or the distance between two points, in points and pixels — no image, no eyeballing |
| `select_agent` | Make an agent the user's active one, optionally the only one allowed to control |
| `check_for_update` | Ask GitHub for a newer release. `install_update`, a tool of its own, installs it only if it is signed with the same certificate as the running copy |

`save_layout`, `apply_saved_layout` and `delete_layout` are three more, older
names for the workspace functions. They exist only with `--tools`, for clients
written against them; new integrations should call
`save_workspace`, `launch_workspace` and `delete_workspace`, which take the
options the old names never grew.

## Several agents at once

Every client registers itself, so `get_state` lists who is online; the user
picks an active agent on the Agents page, or from the menu a right click on the
menu bar icon opens, and an agent can do it with `select_agent`. **Active agent
only** locks changes to the active agent:
everyone else keeps reading state and taking screenshots, but gets a clear 409
on anything that moves windows or edits config. Set `PLONK_AGENT_NAME` in a
client's MCP config to tell two sessions of the same client apart.

## Connecting

```sh
claude mcp add plonk -- npx -y plonk-mcp   # Claude Code
codex mcp add plonk -- npx -y plonk-mcp    # Codex CLI
```

Any MCP client works the same way — give it `npx -y plonk-mcp` as a stdio
server. One-pagers: [Cursor](clients/cursor.md) (with a one-click install
button), [Zed](clients/zed.md), [Cline](clients/cline.md).

A client that cannot spawn a process connects over HTTP instead:
`npx -y plonk-mcp --http` serves Streamable HTTP at
`http://127.0.0.1:43918/mcp` (loopback only, many clients per process,
`--port` to change). That port asks for the same token the app does, so give
the client an `X-Plonk-Token` header holding the contents of
`~/Library/Application Support/Plonk/token` — otherwise the transport would be
a way around the gate rather than through it.

## From a shell

The same package carries a `plonk` command, for the things that are neither an
agent nor a settings window — a Makefile, a Raycast script, a shell alias.
`npm i -g plonk-mcp`, then:

```sh
plonk --version                  # which one this is
plonk ping                       # is the app up
plonk state [--json]             # screens, windows, zone sets, workspaces
plonk snap <app> <zone>          # drop a window into a zone, by number or by name
plonk workspaces                 # list the saved ones
plonk workspaces delete <name>   # delete one
plonk workspaces rename <old> <new>
plonk launch <name> [--screen N] # launch one, optionally onto one monitor
plonk save <name>                # save the desktop as one
plonk zones [--screen N] <set>   # assign a zone set to a monitor
plonk zones save <name> '[{"x":0,"y":0,"w":0.5,"h":1}]' [--screen N] [--gap N]
plonk zones delete <name>        # delete a custom zone set
plonk update [state|check|install]  # check only starts a check; read state after
plonk awake on [--minutes N] [--until HH:MM] [--pid N]
plonk awake off
plonk awake while npm run build  # awake for exactly as long as the build
plonk measure [X Y] [--screen N] [--tolerance N]
plonk text [--mode region|window|screen] [--path FILE]
plonk shot [--mode region|window|screen] [--path FILE]
```

`plonk text | pbcopy` puts a region's words in the clipboard;
`plonk state --json | jq` is the machine-readable half. Everything talks to
`127.0.0.1:43917`, so Plonk.app has to be running.

---

[README](../README.md) · [Check it yourself](verify.md)
