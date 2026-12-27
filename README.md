<p align="center">
  <img src="docs/brand-hero.png" width="800"
       alt="Plonk, a toolbox for your Mac, behind one icon. Beside the name, the Zones page of the app: a set called Priority with one large zone on the left and two smaller ones stacked on the right.">
</p>

<h1 align="center">Plonk</h1>

<p align="center">Zones, workspaces, screenshots, OCR, a ruler and keep-awake.<br>
Native, local, and open to your agent.</p>

<p align="center">
  <img alt="Version" src="https://img.shields.io/github/v/release/ostapondo/Plonk?style=flat-square&color=397768&label=version">
  <img alt="macOS 15+" src="https://img.shields.io/badge/macOS-15%2B-476983?style=flat-square">
  <img alt="Swift 6" src="https://img.shields.io/badge/Swift-6-a6533f?style=flat-square">
  <img alt="No dependencies in the app" src="https://img.shields.io/badge/dependencies-0-637438?style=flat-square">
  <img alt="MIT" src="https://img.shields.io/badge/license-MIT-8c6929?style=flat-square">
  <img alt="MCP" src="https://img.shields.io/badge/MCP-22_tools-a04e57?style=flat-square">
  <img alt="CodeQL" src="https://img.shields.io/github/actions/workflow/status/ostapondo/Plonk/codeql.yml?style=flat-square&label=CodeQL">
  <img alt="OpenSSF Scorecard" src="https://img.shields.io/ossf-scorecard/github.com/ostapondo/Plonk?style=flat-square&label=OpenSSF%20Scorecard">
</p>

<p align="center">
  <a href="https://ostapondo.github.io/Plonk/">Website</a> ·
  <a href="docs/features.md">Features</a> ·
  <a href="docs/agents.md">For agents</a> ·
  <a href="docs/verify.md">Check it yourself</a>
</p>

## Install

macOS 15 or newer, Apple silicon.

```sh
brew install --cask ostapondo/plonk/plonk
```

Grant Accessibility when it asks, then relaunch. Screen Recording is asked for
separately, the first time you capture. Nothing else: no Full Disk Access, no
Automation, no Keychain.

Plonk is signed but not notarized, so macOS holds a copy you download by hand;
the cask takes care of that for you. To check that the file you got was built by
GitHub from the source in this repository, use the
[GitHub CLI](https://cli.github.com):

```sh
gh attestation verify Plonk-<version>.zip -R ostapondo/plonk
```

It prints the commit and the workflow run that built the archive, and fails if
the file was altered or built anywhere else.

<details>
<summary>Installing by hand, checksums, Intel Macs, other window managers, and removing it</summary>

<br>

**Why macOS holds a downloaded copy.** The certificate is self-signed rather
than an Apple Developer ID, because notarizing needs a paid Apple account and
this project does not have one. macOS cannot vouch for who built it, and says
so. The cask skips that check by clearing the quarantine flag for you.

That is a check skipped on your behalf, so here is a stronger one to run before
you open anything:

```sh
gh attestation verify $(brew --cache)/downloads/*--Plonk-*.zip \
  -R ostapondo/plonk
```

It prints the commit and the GitHub Actions run that built this exact archive.
Apple's stamp would tell you a build passed a malware scan. This tells you the
binary came from the source in this repository, with no laptop in between.

**Checksums and offline checks.** Every release carries a
`Plonk-<version>.zip.sha256` file. Put it beside the zip and run
`shasum -a 256 -c Plonk-<version>.zip.sha256` to confirm the download arrived
complete and unchanged. That file is signed the same way as the zip, so
`gh attestation verify` works on it too. The attestation itself is on the
release as `Plonk-<version>.zip.sigstore.json`, for checking offline with
`gh attestation verify --bundle` or with
[cosign](https://github.com/sigstore/cosign).

**Without Homebrew.** Download [the latest release][rel], unzip, drop Plonk.app
into Applications, then clear the flag yourself, which is all the cask does:

```sh
xattr -dr com.apple.quarantine /Applications/Plonk.app
```

Or do the Gatekeeper detour once: open Plonk, dismiss the warning, then System
Settings, Privacy & Security, scroll to Security, **Open Anyway**.

**If you move or rename Plonk.app** later, macOS ties the old grant to the old
path and windows of newly launched apps stop being seen. Remove Plonk from
Privacy & Security, Accessibility, and grant it again.

**On an Intel Mac.** Releases are built for Apple silicon only, so the download
will not run. Building from source ought to work, see [Build](#build), but
nobody has tried it and a report either way is welcome in [issues][hw].

**Next to another window manager.** Rectangle and Magnet are fine, as long as their
shortcuts do not collide. yabai and Amethyst own every window on screen and
will pull windows straight back out of a zone. Run one or the other.

**Removing it.** `brew uninstall --cask plonk`, or quit Plonk and drag it to the
trash. Then delete `~/Library/Application Support/Plonk/`. The login item goes
with the app, and nothing was written anywhere else.

</details>

## What it does

Left click the menu bar icon for the panel, right click it for the menu.
Everything else is in the window.

<table>
  <tr>
    <td width="50%"><img src="docs/card-zones.png" alt="A Terminal window dragged over three zones numbered 1 to 3. The zone it will land in, the second, is outlined in white."><br><b>Zones</b><br>Hold <code>⇧</code> and drag a window, or press <code>⌃⌥</code> and a number</td>
    <td width="50%"><img src="docs/card-capture.png" alt="A region of a window selected for a screenshot, with its size shown, a red arrow drawn on it, and a toolbar with arrow, pen, text and copy buttons."><br><b>Capture</b><br>Mark it up, pin it, or copy the text out of it</td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/card-menu.png" alt="The panel under the menu bar icon: the zones of this screen, the zone sets, three saved workspaces, and Capture, Text, Ruler and Awake."><br><b>One icon</b><br>Zones, sets, workspaces and four tools, a click away</td>
    <td width="50%"><img src="docs/card-agents.png" alt="The sentence browser left, terminal right typed into a field, and under it Safari on the left of the screen and Terminal on the right."><br><b>Agents</b><br>Say it, and the desk is arranged</td>
  </tr>
</table>

| | |
| --- | --- |
| **[Zones](docs/zones.md)** | Draw the places windows go, a set per monitor. Drop windows in by drag, key, voice or the panel |
| **[Workspaces](docs/workspaces.md)** | Save the apps, documents and frames on your desk, and bring them back to the right displays |
| **[Screenshots](docs/features.md)** | A region, a window, a full screen or a scrolling page, at native resolution, with annotations. Pin one on top, static or live |
| **[Text and ruler](docs/features.md)** | `⌃⌥T` copies words out of pixels, on this Mac. `⌃⌥R` measures in points and pixels |
| **[Pulse](docs/features.md)** | Keeps the Mac awake by timer, schedule, open app, charging state or process, then hands sleep back |
| **[Pointer and shortcuts](docs/hotkeys.md)** | Find the cursor, ring clicks, jump displays, list the front app's own shortcuts, run any command by name |
| **[Voice, CLI and agents](docs/agents.md)** | The same tools from speech, a shell, or a script an agent writes over MCP |

Switch off what you do not use in **Settings > General**, under Tools. Off means
off: its page and its part of the panel go, its shortcuts are released, and
agents are refused, while its settings are kept. There is one switch each for
zones, workspaces, screenshots, pointer tools, the ruler, voice and Pulse.

Coming from Rectangle, most of your shortcuts already work, one button imports
the ones you changed, and `rectangle://` scripts need one substitution.
[The details](docs/from-rectangle.md).

**It is early.** Version 0.4.x, one author. Shortcuts, zone files and workspaces
are settled. The MCP tool names and the HTTP API are not, and can still change
between minor versions. [CHANGELOG.md](CHANGELOG.md) says what moved. If
something breaks, **Report a bug** is in the sidebar's bottom corner.

## For agents

```sh
claude mcp add plonk -- npx -y plonk-mcp   # Claude Code
codex mcp add plonk -- npx -y plonk-mcp    # Codex CLI
```

Any MCP client works, over stdio or HTTP, with Node 18 or newer. One-pagers for
[Cursor](docs/clients/cursor.md), [Zed](docs/clients/zed.md) and
[Cline](docs/clients/cline.md). For Claude Desktop, download
`plonk-<version>.mcpb` from the [latest release][rel] and open it: the bundle
carries the server and its dependencies, so nothing is fetched at launch. In
Claude Code it can also be a plugin, pinned to the release it shipped with:

```
/plugin marketplace add ostapondo/plonk
/plugin install plonk@plonk
```

Then ask for things in a sentence:

```
keep the Mac awake until this build finishes
read the error out of that dialog and tell me what it says
put the browser on the left, then save this desk as "review"
```

Several agents can connect at once, with an optional mode that locks changes to
the active one. The same package carries a `plonk` command:

```sh
plonk launch review              # a saved workspace
plonk awake while npm run build  # awake for exactly as long as the build
plonk text | pbcopy              # OCR a region into the clipboard
```

[For agents](docs/agents.md) has every tool, the multi-agent rules, the HTTP
transport and the rest of the CLI.

## Privacy

No account, no cloud, no telemetry. The API binds to `127.0.0.1`, refuses
anything carrying headers a browser cannot suppress, and is gated on a token
only you can read. The one thing Plonk goes online for is updates: a check that
carries no identifier and can be switched off, and the download from GitHub when
one is installed.

None of that is a claim you have to take on trust. Releases are built and signed
on GitHub's runners and ship with an attestation, so the binary on your Mac ties
back to the commit it came from. **[Check it yourself](docs/verify.md)** has the
command that tests each claim, and [SECURITY.md](SECURITY.md) says where each
promise stops.

## Under the hood

<p align="center">
  <img src="docs/flow.png" width="760"
       alt="Your agent, any MCP client, talks to the MCP server plonk-mcp over stdio, which talks to Plonk at 127.0.0.1:43917 over loopback.">
</p>

- The app is the single source of truth. The MCP server is a stateless bridge,
  and the `plonk` command calls the app directly.
- `App/` is the Swift menu bar app, `mcp/` the TypeScript MCP server.
- Config is plain JSON at `~/Library/Application Support/Plonk/config.json`.

## Build

Eight commands, and they are what CI runs on every pull request. Each line is a
subshell, so paste the block from the repository root.

```sh
(cd App && swift build)                    # the app compiles
./scripts/test.sh                          # the unit suite
./scripts/lint.sh                          # style rules, no dependencies
./scripts/format.sh --check                # Swift formatting; drop --check to fix it
(cd mcp && npm ci && npm test)             # the MCP server
node scripts/check-zone-sets.mjs           # the layouts in zone-sets/
node scripts/check-strings.mjs             # every word the user reads
./scripts/check-security-claims.sh         # what SECURITY.md promises
```

None of that needs a signing certificate. Zone geometry, config decoding, HTTP
routing, MCP tools, voice parsing, the CLI and every document here are reachable
from that loop, and most changes need nothing more.

Producing a launchable `Plonk.app` does need one. Make your own once with
`./scripts/make-signing-cert.sh`, then run `./scripts/build.sh`. macOS ties
Accessibility and Screen Recording to the code signature, and an ad-hoc one
changes every build, so a stable certificate is what stops rebuilds from
resetting permissions.

## Contributing

Bug reports, zone sets, client one-pagers and code are all welcome. None of them
need a signing certificate.

- **The smallest useful change is one JSON file** in [`zone-sets/`](zone-sets/),
  a gallery of layouts worth copying. Draw it in the app, read the numbers out of
  `plonk state --json`, open a pull request.
- **[good first issue][gfi]** issues are written to be picked up cold: where the
  code is, how to tell it worked, and a prompt you can hand to an agent, since
  [AGENTS.md](AGENTS.md) already explains the repo to one.
- **[needs-hardware][hw]** asks for a desk nobody here has. A report from three
  monitors or an ultrawide is worth more than a patch, and needs no Swift.

[CONTRIBUTING.md](CONTRIBUTING.md) has the rest, including how long a review
takes, and [docs/design/rules.md](docs/design/rules.md) how the interface is
drawn. Questions and half-formed ideas go to
[Discussions](https://github.com/ostapondo/plonk/discussions). A security
problem goes through [SECURITY.md](SECURITY.md), not a public issue. Everyone
taking part follows the [Code of Conduct](CODE_OF_CONDUCT.md).

[gfi]: https://github.com/ostapondo/plonk/issues?q=is%3Aissue+is%3Aopen+label%3A%22good+first+issue%22
[hw]: https://github.com/ostapondo/plonk/issues?q=is%3Aissue+is%3Aopen+label%3Aneeds-hardware
[rel]: https://github.com/ostapondo/plonk/releases/latest

## License

MIT © [ostapondo](https://github.com/ostapondo)
