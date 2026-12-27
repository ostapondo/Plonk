# Design rules

How Plonk's interface is drawn, for people and for agents. This is the only copy
of these rules; other files link here. When a rule and the code disagree, one of
them is a bug: fix it in the same pull request.

Everything named in `code` is a real type, modifier or token in
[`App/Sources/plonk/`](../../App/Sources/plonk). Read its comment before using it.

## The short version

- The desk is the subject. Pictures of zones carry the color, everything else is
  graphite, glass and text.
- **Color is a zone number.** The one accent marks a control that is on.
- **Few words.** A row has a name and a control. The explanation is behind "?".
- **Nothing the user must act on is hidden.** Warnings, errors and live states
  are on the page.
- Compose what exists. A page that needs a new component is rare, and a page that
  needs a hex color is wrong.

## Color

All colors come from `Ink`. A token resolves light and dark by itself, so a view
never reads the color scheme. The values are here to compare against a picture,
not to be typed into a view.

| Token | Dark | Light | For |
| --- | --- | --- | --- |
| `Ink.text` | `#EDEDEB` | `#171717` | What a row is about |
| `Ink.secondary` | `#CACAC7` | `#3C3E3C` | A value beside a row, a tab that is not open |
| `Ink.tertiary`, `.muted()` | `#B2B2AF` | `#4C4F4C` | Headings, subtitles, units, icons |
| `Ink.warning` | `#F0B35A` | `#8A5200` | Something is off |
| `Ink.error` | `#FF9A8F` | `#B3261E` | Something failed |
| `Ink.page` | `#18181A` | `#FAFAF9` | The window's own color, solid |
| `Ink.wash` | page at 76% | page at 78% | The same, in the glass of a palette or panel |
| `Ink.ground` | page at 62% | page at 50% | Over the glass the main window stands on |
| `Ink.panel` | white 7% | white 42% | The sidebar without glass |
| `Ink.bar` | `#3A3A3C` 42% | white 46% | The command bar |
| `Ink.control` | white 10% | white 55% | Buttons, selects, tiles |
| `Ink.selected` | white 13% | `#171717` 9% | The open row, the chosen segment |
| `Ink.well` | black 30% | `#171717` 7% | Text fields, the frame round a canvas |
| `Ink.float` | `#1C1C1E` | `#FFFFFF` | A label floating over content |
| `Ink.hairline` | `#EDEDEB` 9% | `#171717` 10% | Between rows, under tabs |
| `Ink.line` | `#EDEDEB` 18% | `#171717` 20% | Round a key cap or a well |
| `Ink.edge` | white 20% | `#171717` 14% | Round glass and controls |
| `Ink.rim` | white 26% | white 90% | Light on the top edge of glass, fading by the middle |
| `Ink.accent` | `#9CB5A6` | `#3D6350` | Switches that are on, sliders, the prompt |
| `Ink.prominent`, `Ink.onProminent` | `#EDEDEB`, `#161617` | `#1F211F`, `#FFFFFF` | The one main button, and its text |
| `Ink.lit` | `#FCA829` | `#B87400` | The Awake icon while it is on |

**Zones** use `Ink.zone(_:)`, or `Ink.zoneTint(_:)` in AppKit, by zero-based
index:

| 1 | 2 | 3 | 4 | 5 | 6 |
| --- | --- | --- | --- | --- | --- |
| `#A6533F` | `#8C6929` | `#397768` | `#476983` | `#637438` | `#A04E57` |

They are the same in light and dark, and all of them carry white text. Past six
they repeat, so the number is always drawn: color repeats what the number says
and never replaces it. A set that is not in use is drawn grey.

- Do not use a zone color for a button, a badge or a heading.
- Do not use the accent to decorate. A selected row is a lift (`Ink.selected`),
  not a tint.
- No gradients, glows or colored shadows. The light on the edge of glass is the one
  exception, and `GlassSurface` draws it.
- Use the `Ink` text tokens, not SwiftUI's `.secondary` and `.tertiary`: those are
  too faint over the desktop.

The user can change two things. An accent chosen in Settings > Appearance colors
the zone overlay and the pointer tools, not the controls in the window, and Color
in Zones > Behavior paints the whole overlay in one color. `ZoneAppearance`
decides between them.

## Space and shape

- Distances are multiples of 4. A row that lines up with its neighbour may take 2.
- `PageScroll` has the margins: 32 at the sides, 20 in a narrow window. The window
  itself leaves room at the bottom for the command bar. A page adds none of its own.
- Between sections 24, or 28 inside `Columns`. The gutter between columns is 40.
- A settings row is at least 44 high.
- Corners: `Ink.radius` 12 for a card or tile, `Ink.panelRadius` 14 for the
  sidebar, `Ink.cornerRadius` 20 for the menu bar panel and a notice,
  `Ink.floatRadius` 22 for a palette, 10 for a well. Buttons are capsules.
- Sections and rows sit straight on the page. `.card()` is for something that is
  one object, such as a saved workspace. Never put a card in a card.

## Type

The system font, regular and medium. No bold, no capitals for emphasis, no letters
spaced apart.

| | |
| --- | --- |
| Page title | 28 medium, from `PageShell` |
| Section heading | 13 medium, `Ink.tertiary`, from `SectionHead` |
| Row, button, tab | 13; buttons and tabs medium |
| Subtitle, notice, compact button | 12 |
| Keys, paths, addresses, sizes, the command prompt | Monospaced |

## Buttons and labels

| | |
| --- | --- |
| `.buttonStyle(.chipProminent)` | The one main action of a page. One, or none |
| `.buttonStyle(.chip)` | Every other button with words |
| `.buttonStyle(.chipCompact)` | Beside a line of text or in a dense list |
| `.buttonStyle(.textLink)` | A step to somewhere else, inside text |
| `IconButton` | Only where the word does not fit. Its name shows on hover and is read aloud |
| `MoreMenu` | The actions that did not fit |

- Sentence case: "Capture region", not "Capture Region".
- Start with a verb and name the thing: "Edit zones", "Restore defaults". One word
  is enough when the page already names the thing.
- No ellipsis at the end, whatever the button opens.
- A label is never cut. Let a row of buttons wrap (`FlowLayout`), or fold the
  lesser ones into `MoreMenu`.
- Ask before something that cannot be undone, and say what will be lost: deleting a
  workspace or a zone set, restoring every shortcut.

## Words

- A row's name is what it is called, in a few words. Its `detail` explains it, and
  `SettingsSection` gathers those behind the section's "?".
- **Behind "?"**: how a setting behaves, why it is off by default, what it is for.
- **Always on the page**: a missing permission and its Grant button, a failure, a
  state that is running now, and the reason something does not work. Those are a
  `Notice`, passed to the row or section, or `NoticeText` for a whole page.
- One word per thing everywhere: zone set, workspace, display, Tools, Ignored apps.
  Look in `Localizable.strings` before naming anything.
- Plain sentences. No slogans, no exclamation marks, no emoji. `⌃⌥⇧↩` are keys and
  are fine.

## Pages

The order on a page is fixed: title and actions, the thing being worked on,
settings, shortcuts.

- `PageShell` draws the title, its "?", the actions and the tabs. Home alone uses
  `PageScroll` bare.
- The sidebar has six destinations: Home, Zones, Workspaces, Capture, Agents, and
  Settings at the bottom. A new page is a tab of one of them, through `parent` in
  `SettingsPages.all`. A seventh destination needs a discussion first.
- A page's `id` never changes. The palette, the menus and the code open it by that.
- **Tabs.** The pages of a destination become tabs by themselves. Use `TabBar` only
  to split one page, the way Zones has Behavior and Shortcuts. Never put tabs
  under tabs.
- A tool that is switched off takes its page, its tab and its part of the menu bar
  panel with it.
- Settings go in two columns with `Columns`, which stacks them when there is no
  room.

## A narrow window

The window goes down to 620 by 520. Below 780 the sidebar becomes a rail of icons,
and `\.narrowWindow` is set.

- Check every page at 620. Nothing scrolls sideways and nothing is cut.
- In the rail each icon has a `railLabel`, which appears at once on hover and on
  keyboard focus. Warnings and Report a bug stay there as icons.
- A row of choices may become a `SelectMenu`, and extra actions a `MoreMenu`. A
  setting never disappears because the window is narrow.

## Several displays

- With one display there is no display picker. With two or more, `ZoneScreenCards`
  shows each with its name and its set, and becomes a menu in a narrow window.
- Draw a display in its own proportions, portrait ones too.
- Say "display" for the thing you plug in, or its name. "Screen" is what is on it:
  "screen edges", "keep the screen awake". The number of a display changes when one is unplugged,
  so nothing is stored or explained by it.
- A panel belongs to the display it was opened on.

## Which component

| To show | Use |
| --- | --- |
| A group of settings | `SettingsSection` with `ToggleRow`, `SelectRow`, `SegmentedRow`, `MeasureRow`, `ColorRow` or `SettingRow` |
| Something taller than a row | `SettingBlock` |
| A heading over anything else | `SectionHead` |
| A choice among a few short words | `SegmentedChoice` |
| A choice among many | `SelectMenu` |
| A switch | `Toggle` with `.toggleStyle(.ink)` |
| A line of text to type | `LineField` |
| Keys | `KeyCaps`; `ShortcutRows` to set them, `ShortcutRunRows` for a numbered run |
| A whole screen of zones, with its ruler | `ZoneBoard` |
| One readable zone | `ZoneTile` |
| A zone set the size of an icon | `ZoneShape` |
| Where one shortcut puts a window | `PlacementPicture` |
| A message after an action | `HUD` |

Pictures of zones share their arithmetic, `ZoneDrawing`. A new one is one of the
four above, not a fifth. Icons are SF Symbols.

## Glass

Liquid Glass exists on macOS 26 and only when Material is on in Settings >
Appearance. Everything goes through `glassSurface`, `glassCapsule`, `cardControl`
or `floatingPanel`, which draw the fallback too: a material where something floats,
a fill, and an `Ink.edge` outline.

- Never call `.glassEffect` in a view, and never check the system version there.
  Read `\.glassOn` if the drawing really has to differ.
- A new window applies `.glass(from: model)` at its root.
- Glass is for what floats or can be pressed. Text sits on the page.
- Glass keeps the fill and the outline. Over a plain page it has nothing to bend and
  disappears without them. A caller adds neither; `GlassSurface` draws both.
- Glass casts a shadow of its own. A window that is one piece of glass uses
  `floatingPanel`, which clips it, or the window's shadow draws a square frame.
- The main window stands on glass, so the desktop's colors show through. A system
  material there turns them grey.
- Check both. Without glass, in the light theme, a control still needs a visible
  outline.

## Outside the window

- **Menu bar panel**, on a left click: 320 wide. In order: a missing permission, the
  zones of that display, the zone sets, workspaces, and up to four tools. It is
  for acting at once, so it has no settings. A choice that shows its result in the
  panel leaves it open, anything else closes it. `StatusPanelContent` says what is
  in it, and arrow keys reach all of it.
- **Menu**, on a right click or `⌃`-click: Open Plonk, Settings, active agent, an
  update when there is one, Quit. Do not add to it what belongs in the panel or
  the window. If the panel would be empty, the left click opens the menu.
- **Icon**: the cube, a template image at rest. Faint while keep-awake is on hold,
  gold while awake, red on the left with the lid closed. A dot is a missing
  permission or, if there is none, an update. `StatusIconState` decides, and the
  tooltip says the same in words.
- **Overlay** while dragging: flat zones, a white number at the lower left, the name
  under it. The zone that will take the window is stronger and has a white outline with a
  thin dark edge,
  so it does not depend on color. No shadows, and nothing that moves without the
  pointer.
- **Palettes** use `floatingPanel()`, a list with `rowHighlight`, and `PaletteFooter`
  for the keys. They work entirely from the keyboard, and Escape closes them.

- **Screenshot tools**: Quick Actions, its style panel and the editor's canvas lie on
  somebody else's pixels, so they keep a dark toolbar of their own in both themes
  (`QuickShotToolbar.surface`). Match those when working there, not the window.

## Languages

- Every word is a key in `Localizable.strings`, in every catalog. AGENTS.md has the
  recipe under "Text", and `node scripts/check-strings.mjs` checks it.
- Leave room. Nothing has a width that fits only the English word, and a counted
  thing goes in `Localizable.stringsdict`.
- Do not build a sentence from pieces.

## Accessibility

- An icon without words has a label. A picture has one, or is hidden when the text
  beside it says the same.
- State is said with a trait or a value (`.isSelected`), not only with color.
- Everything works from the keyboard, and the focus ring follows the shape of the
  control (`contentShape` with `.focusEffect`).
- Text keeps 4.5 to 1 against what is behind it, over a light desktop and a dark
  one.
- With Reduce Motion on, things change without moving.
- Go through a new page once with VoiceOver and once with the keyboard alone.

## Look at it before sending it

The snapshot tests draw the real views to a PNG. They need no
signing certificate, and put nothing on screen unless `PLONK_GLASS=1` is set.

```sh
PLONK_SNAPSHOT=/tmp/zones.png PLONK_PAGE=zones ./scripts/test.sh --filter PageSnapshotTests
PLONK_SNAPSHOT=/tmp/panel.png PLONK_SURFACE=panel ./scripts/test.sh --filter SurfaceSnapshotTests
PLONK_SNAPSHOT=/tmp/home.png PLONK_STATE=attention ./scripts/test.sh --filter HomeSnapshotTests
```

| | |
| --- | --- |
| `PLONK_PAGE` | A page id, or several with commas: `home`, `zones`, `workspaces`, `shot`, `mouse`, `ruler`, `ai`, `voice`, `features`, `appearance`, `shortcuts`, `awake`, `update` |
| `PLONK_SURFACE` | `panel`, `icons`, `overlay`, `palette`, `zonesets`, `zonekeys`, `setmanager`, `editor`, `guide`, `hud`, `hudpicture` |
| `PLONK_THEME` | `light`; dark without it |
| `PLONK_SIZE` | `620x720` for the narrow window; `1040x720` without it |
| `PLONK_SCREENS` | `1` to `4`, or `portrait` |
| `PLONK_WARN=1`, `PLONK_FULL=1` | With every warning, and with lists filled |
| `PLONK_GLASS=1` | Real Liquid Glass over a colored desktop, on macOS 26. Opens a window behind the others for a moment |
| `PLONK_OFF` | Tools to switch off, with commas |
| `PLONK_SET`, `PLONK_TAB=shortcuts` | The zone set on the first display, `edge` for none; the second tab of Zones |
| `PLONK_STATE` | For the panel: `awake`, `held`, `edge`, `nowindow`, `excluded`, `many`, `keys` |

A change to a page is checked at 1040 and 620, dark and light. Without
`PLONK_GLASS=1` the pictures show solid surfaces, so look with it too: glass is
what most people on macOS 26 see. [`shots/`](shots) has what the pages look like now.

## Do and do not

| Do | Do not |
| --- | --- |
| `SettingRow(…, detail:)` | A paragraph under a heading |
| `Notice` for a missing permission | A warning behind "?" |
| `Ink.zone(index)` with the number drawn | A zone told by color alone |
| `.chipProminent` once | Two main buttons side by side |
| `MoreMenu` when it is tight | A label cut with "…" |
| "Launch at login" | "Launch at Login…" |
| `model.binding(\.field)` in a row | State of your own that mirrors a setting |
| A tab in an existing destination | A new sidebar entry |
