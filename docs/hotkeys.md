# Hotkeys

<p align="center">
  <img src="hotkeys.svg" alt="Where each hotkey puts the front window" width="720">
</p>

<p align="center">
  All on <code>⌃⌥</code>. Every one of them is rebindable, and any of them can be unbound, in
  Settings > Keyboard.
</p>

| | |
| --- | --- |
| `⌃⌥` arrows, `U I J K`, `↩`, `C` | Halves, quarters, maximize, centre. A half pressed again takes two thirds, then a third |
| `⌃⌥⌘←` · `⌃⌥⌘→` | Throw the window to the previous · next display |
| `⌃⌥-` · `⌃⌥=` | Smaller · larger, 30 points about the centre |
| `⌃⌥1`–`⌃⌥9`, `⌃⌥0` | Into a numbered zone, or back where it was |
| `⌃⌥⇧1`–`⌃⌥⇧9` | Swap the whole zone set on this screen |
| `⌃⌥L` | The zone sets as a list on screen — pick one, or press `E` to edit it |
| `⌃⌥⇧` arrows | Focus the window that is actually in that direction |
| `` ⌃⌥` `` · `` ⌃⌥⇧` `` | Next window in this zone · the previous one |
| `⌃⌥Z` | Show the zones. Hold it and click one, or press its digit, and the front window goes there |
| `⌃⌥S` · `⌃⌥T` | Grab a region · lift the text out of one |
| `⌃⌥R` | Measure what is under the pointer |
| `⌃⌥⇧/` | Every shortcut the front app has |
| `⌃⌥/` · `⌃⌥\` | Find the pointer · jump it to the next screen |
| `⌃⌥V` | Hold to talk |
| `⌃⌥A` | Command palette — run anything by name, or type a sentence for the agent |

## Region screenshot Quick Actions

With the screenshot canvas focused:

| Keys | What happens |
| --- | --- |
| `Esc` | Cancel |
| `Return` | Copy the selection |
| `T` | Pin the selection, static or live as the Capture page says |
| `⌘S` | Save to the folder named on the Capture page |
| `⌘Z` · `⌘⇧Z` | Undo · redo a mark |

These follow the letter a key types, so on AZERTY or Dvorak `⌘Z` is the key
labelled Z. On a non-Latin layout they fall back to where S, T and Z sit on a US
keyboard. Save As uses the standard macOS save panel shortcuts while that panel
has focus.

`T` pins only while "After capture" is set to Quick Actions, and does nothing
while you are typing text on the screenshot.

A focused pin closes with `⌘W`. Press `T` on a pin to unpin it into the
screenshot editor; a live pin freezes its current frame first. If an editor is
already open, that one comes forward instead and the pin stays.

## Without a key

Every one of these has a name, and a URL that runs it. Useful where a keyboard
shortcut is the wrong shape: a Raycast script, an Alfred workflow, a Stream
Deck button, a line in a Makefile.

```sh
open -g "plonk://execute-action?name=left-half"
open -g "plonk://execute-action?name=zone-3"
open -g "plonk://execute-action?name=ruler"
```

The names are `left-half`, `right-half`, `top-half`, `bottom-half`,
`top-left`, `top-right`, `bottom-left`, `bottom-right`, `maximize`, `center`,
`next-display`, `previous-display`, `larger`, `smaller`,
`unsnap`, `zone-1` to `zone-9`, `zone-set-1` to `zone-set-9`,
`zone-set-palette`, `cycle-zone`, `cycle-zone-back`, `focus-left`,
`focus-right`, `focus-up`, `focus-down`, `show-zones`, `capture-region`,
`capture-text`, `ruler`, `find-cursor`,
`jump-cursor`, `shortcut-guide` and `command-palette`.

`voice` is not one of them. Holding `⌃⌥V` talks and letting go stops, and a URL
has no second half, so one would leave the microphone listening with nothing to
close it. Asking for it says so rather than starting it.

The first fourteen are spelled the way Rectangle spells them, and `restore` is
accepted for `unsnap`, so a config written against `rectangle://` works after
one substitution. [Coming from Rectangle](from-rectangle.md) has that, and the
switch that skips it.

A name nothing answers to says so on screen rather than failing quietly, since
the caller is a script with nowhere to receive an error.

---

[Zones](zones.md) · [Workspaces](workspaces.md) · [Everything else](features.md) ·
[Coming from Rectangle](from-rectangle.md) · [README](../README.md)
