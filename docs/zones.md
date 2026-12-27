# Zones

<p align="center">
  <img src="zone-swap.svg" alt="The same screen under two zone sets. In the first, zone 1 is a narrow left rail, zone 2 the wide middle, zone 3 the right column; after ⌃⌥⇧2 the shape is different but the numbers are not, so the window in zone 2 is still in zone 2" width="720">
</p>

<p align="center">
  <img src="zone-sets.svg" alt="Five built-in zone sets and a sixth, irregular one drawn by hand" width="720">
</p>

Five sets ship with it. Everything past that you draw yourself: any number of
zones, any size, overlapping if you want — a narrow rail for chat, a wide middle
split in two, a strip for the terminal. Or describe it and let the agent build
it. **Edit** on the Zones page opens the editor over the real screen, and **New
set** starts from nothing. The settings named below are on the same page, under
Behavior.

| | |
| --- | --- |
| **Editor** | Click to cut a zone into top and bottom, right-click or `⇧`-click into left and right, `✕` to delete and let the neighbours heal over the gap |
| **Dividers** | Drag one to resize both sides at once. It is pulled onto halves, thirds, quarters and the edges of neighbouring zones from within twelve points, and left exactly where you drop it otherwise |
| **Per monitor** | Each screen gets its own set, remembered by display, not by index |
| **Overlap** | Allowed — the smallest zone under the cursor wins |
| **Trigger** | Drag a window and hold `⇧`. **Show zones** can make every drag show them instead, and then the modifier hides them, so a free move stays one keypress away. **Modifier** picks `⇧`, `⌥` or `⌃`. With **Shake to show zones** on, wiggling the window sideways brings them up without the modifier |
| **From the menu bar** | Click the Plonk icon and then a zone in the panel: the front window goes there. The sets are under the zones |
| **By click** | Hold `⌃⌥Z` and the zones stay up on every screen. Click one, or press its digit while holding, and the front window goes there. Let go and they linger a moment, still clickable |
| **Span** | Hold `⌘` as well: the zone you started over and the one under the cursor become a single drop, so two columns make one wide window without editing the set |
| **By number** | `⌃⌥1`–`⌃⌥9` drop the front window into the zone the overlay draws that number on. `⌃⌥0` gives it back the frame it had before Plonk first moved it |
| **Or none** | Edge snapping instead: middles are halves, top is maximize, corners are quarters |
| **Or hover the line** | Bring the cursor near the border between two zones and both light up, with no `⌘` held |
| **Whole sets** | `⌃⌥⇧1`–`⌃⌥⇧9` swap the set on the screen the cursor is on. Windows already sitting in a numbered zone move to where that number is now |
| **Picking one** | `⌃⌥L` draws the sets for that screen as a list: arrows or the digit to pick, `return` to use it, `E` to open it in the editor, `N` for a new one |
| **Look** | Opacity, colour, numbers on or off, every screen's zones shown while dragging. Each zone has a colour of its own until you pick one colour for all of them |
| **Gap** | Under Windows, 0 to start with. It is real: a window keeps that much space around it. This is the default, and a set can have its own in the editor's Gap row |
| **Displays** | With **Restore on reconnect** on, unplug a monitor and plug it back in and the windows go back where they sat, and with **Restore every window** not only the ones Plonk placed: the desk on screen is noted as windows move, per set of monitors, and put back when that set returns. A window Plonk placed that the note has no line for returns to its zone |
| **Names** | A zone can be called something — chat, editor, log — in the editor. The overlay draws it under the number, "put this in chat" works out loud, and an agent can hand `snap_window` the name instead of the number |
| **Ignored apps** | A list of apps Plonk keeps its hands off, under App rules: games, remote desktops, anything that manages its own geometry. Asking an agent to place one still works; that names the window on purpose |
| **New windows** | A window that opens can go where that app's last one went (**New windows to last zone**), or into the first zone nobody is in (**Fill empty zones**). Both are off to start with |
| **Open in a zone** | An app can be told where its windows open: a zone, and if it matters a monitor. Written down, so it outlives a relaunch where the habit does not, and it wins when both apply. `set_app_rule` is the same thing said to an agent |

---

[Workspaces](workspaces.md) · [Hotkeys](hotkeys.md) · [Everything else](features.md) ·
[Coming from Rectangle](from-rectangle.md) · [README](../README.md)
