# Everything else

The parts that are not zones, workspaces or hotkeys.

## The menu bar icon

Left click opens a panel under the icon. Right click, or `⌃`-click, opens a
short menu.

| | |
| --- | --- |
| **The panel** | The zones of the screen the icon is on: click one and the front window goes there. Under them the zone sets, then the saved workspaces, then Capture, Text, Ruler and Awake. Arrow keys move through it, `↩` presses, Escape closes. Picking a set or Awake leaves the panel open; the rest closes it. A permission that is missing sits at the top with a Grant button. A tool that is switched off is not in it |
| **The menu** | Open Plonk, Settings, the active agent, the update when there is one, and Quit |
| **The cube** | Plain at rest. Gold while Plonk keeps the Mac awake, faint while that is on hold, for example on battery, and red on its left side while the Mac is kept running with the lid closed. A dot beside it means a permission is missing, or an update is ready |

Everything else is in the window: Home, Zones, Workspaces, Capture and Agents in
the sidebar, and Settings under them. `⌘K` or the bar at the bottom of the window
runs any command by name. **Report a bug** is the button in the sidebar's bottom
corner.

## The tools

| | |
| --- | --- |
| **Pulse** | One session that holds the Mac up, and optionally holds your chat status at available with it. The first level is IOKit power assertions, not a jiggler: nothing is typed and nothing moves. The second posts a Shift keypress every two minutes to reset the idle timer that Slack and Teams read. That reset postpones sleep by itself, which is why these are two levels of one thing rather than two switches: being available always included being awake, and the old pair let you turn on the half that could not do the job. A session starts by hand, on a schedule (hours and weekdays, and a window may cross midnight), while a chosen app is open, while the Mac is charging, or from an agent — and ends when you say: after N minutes, at a wall-clock time, or the moment a process exits. `plonk awake while npm run build` holds the Mac up for exactly as long as the build lasts and not a second longer. Display-on or system-only, and pause on battery if you want it. Closing the lid is a forced sleep no assertion can hold off, so the lid-closed switch is a different animal: it turns system sleep off outright, asks for your password once, and a root guard puts it back when you switch it off, and within a minute of Plonk being gone for good. The guard outlives a relaunch, so an update does not ask again. All of it is in Settings > Pulse |
| **Screenshots** | Use Plonk to select a region, a full screen or a window. Hold Shift to select multiple windows on one display. Mark up with pen, line, arrow, rectangle, ellipse, highlighter, mosaic, Highlight region and numbered steps with descriptions. Saves at native resolution. In region Quick Actions, press `S` to capture a long image while scrolling down through a page or document. The settings are on the Capture page, beside Pointer & clicks and Ruler |
| **Text** | `⌃⌥T` selects an area and copies the words in it, including text that is only pixels — a screenshot, a paused video, a PDF that will not let you select. Recognition is on-device; `plonk text \| grep …` works too |
| **Ruler** | `⌃⌥R`, then hover: Plonk reads the pixels and measures how far the pointer can travel each way before it meets an edge — the width of a row, the height of a bar, the gap between two things — and draws each run as its own dimension line. Drag instead for a straight-line distance. Points and pixels both, because a 44-point tap target is 88 pixels and only one of those numbers is in the asset. Click copies, `Space` re-photographs the screen, Escape ends it |
| **Pinned screenshots** | Pin a region from Quick Actions, with After capture set to Quick Actions. Pin screenshot, on the Capture page, chooses a static screenshot or a live view. Then move or zoom the floating window. Unpin a pin to continue editing; a live pin freezes its current frame |
| **Shortcut guide** | `⌃⌥⇧/` lists every shortcut the front app has, read from its own menus rather than from a table someone has to keep up to date |
| **Pointer** | Find the cursor, ring every click for a screen recording, crosshairs, and a key that warps the pointer to the next display. Rings and crosshairs use the zone color, or the accent when none is set, until they are given one of their own, and the ring picks its shape, size, line weight and how long it lasts; right clicks can be a different color from left ones |
| **Grab anywhere** | Hold a key and drag a window from any point inside it; right-drag resizes from the nearest edge. It is in Zones > Behavior, and off by default, because option-drag already means something in plenty of apps |
| **Notices** | A panel in the top-right corner, not Notification Center: no permission to ask for, nothing left in your history, and it can show the screenshot instead of describing it |
| **Switches** | One for each of zones, workspaces, screenshots, pointer tools, the ruler, voice and Pulse, in Settings > General under Tools. Off means off everywhere: its page or tab goes, its part of the menu bar panel goes, its shortcuts are released to other apps, its manager stands down, and its routes answer an agent with a 409 saying which tool is off. `disabled_features` in `/state` is that list. Settings are kept, so switching one back on restores what was there. The shortcut guide and the command palette have no switch, being the app itself rather than a module |
| **Updates** | One button in Settings > Updates. The download is checked against the checksum GitHub published for it before it is unpacked, and Plonk installs a build only if it is signed with the same certificate as the copy you are running — the same test macOS applies, so your Accessibility and Screen Recording grants carry over instead of being asked for again. Anything that fails is discarded and nothing is replaced. Switch **Check automatically** off and the app looks only when you press the button |

---

[Zones](zones.md) · [Workspaces](workspaces.md) · [Hotkeys](hotkeys.md) ·
[Coming from Rectangle](from-rectangle.md) · [README](../README.md)
