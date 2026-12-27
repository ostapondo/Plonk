# Security

Plonk asks for Accessibility and Screen Recording. Those are the two permissions
that let one app read and move another's windows and see what is on your screen,
and an agent on the other end of them can do both without you watching. That is
a lot to hand a menu bar app you found on the internet.

This page is what you can check instead of trusting it, what the checks actually
prove, and where they stop.

## What Plonk can do

| | |
| --- | --- |
| **Accessibility** | Move and resize windows of other apps, and read their titles, frames and menu shortcuts. It is also what lets the optional grab-and-move intercept a modifier-drag, and what the pointer tools use to watch the mouse without touching it. During a scrolling capture, Plonk filters mouse input so manual scrolling in the selected area reaches the underlying app through macOS. In automatic mode it posts vertical scroll events to the macOS event stream. It reads the target's vertical scrollbar position and maximum, when available, to detect the end of the content. Pulse's **Show me as available** posts a Shift keypress every two minutes, and grab-and-move posts back a click it intercepted that turned out not to be a drag; both are off until you turn them on. Granted by you, revocable in System Settings > Privacy & Security |
| **Screen Recording** | Capture a region, a window or a screen, when a capture is asked for. A region capture takes a snapshot of each display to show the interactive picker, whether it ends in Quick Actions, the editor or text recognition. Capture Window shows the same picker, then captures each window you choose with `screencapture -l`. Full-screen Quick Actions take a snapshot of the display under the pointer. macOS shows its own indicator every time. Reading text off a capture uses the same permission and no other — recognition is Apple's Vision framework, running on this Mac — and so does a live pin, which streams a region to a floating window and writes nothing anywhere. Scrolling Capture streams the selected region during the scrolling capture session, excludes Plonk’s windows and keeps the accepted image in memory until you choose an output |
| **Microphone / Speech** | Only while a push-to-talk key is held. Transcription happens on this Mac |
| **Disk** | One directory: `~/Library/Application Support/Plonk/`, plus wherever you save a screenshot, plus the system's temporary folder: a capture on its way to you, the error output of an agent command you configured, and an update while it is unpacked |
| **Login item** | Registered on first launch, through `SMAppService` — see below |
| **Administrator** | Never, with one exception you start yourself: **Keep running with the lid closed** in Settings > Pulse — see below |
| **Agent commands** | None ship with the app. If you add an `agentAdapters` entry to `config.json`, Plonk runs that command in your shell when the agent it names is asked something; what it connects to is that tool's business, not Plonk's |
| **Network** | One host for the update check, `api.github.com`; when an update is installed, the release archive from the download address that check returned, which is GitHub's; and one loopback listener on `127.0.0.1:43917` |

## What it cannot do

The bundle ships with **no entitlements at all**, under the hardened runtime.
Check the copy you have:

```sh
codesign -d --entitlements - --xml /Applications/Plonk.app   # empty
codesign -dv --verbose=2 /Applications/Plonk.app 2>&1 | grep flags   # flags=0x10000(runtime)
```

There is no Full Disk Access, no Automation (it cannot script other apps), no
Keychain access, no installer package, and no helper daemon or privileged tool
installed on your Mac. It is one binary in one bundle.

**One switch runs something as root, and only while it is on.** Closing the lid
forces sleep, and the only setting macOS has against that is `pmset`'s
system-wide `disablesleep`, which needs an administrator. **Keep running with
the lid closed**, off by default, asks for your password in macOS's own dialog;
Plonk never sees it. The prompt authorizes one command: it turns `disablesleep`
on and leaves a short shell loop running as root. Every two seconds the loop
checks that a flag file in Plonk's support folder is still there and that a
process called `plonk` is running. When the file goes, or no such process has
been seen for a minute, it turns `disablesleep` back off, deletes the file and
exits. It reads nothing else and takes no input. Nothing is written outside the
support folder and it does not survive a restart, but `disablesleep` is a system
setting: a Mac that loses power while the switch is on may come back with it
still set, and `sudo pmset -a disablesleep 0` clears it. The whole script is
`guardScript` in
[LidSleep.swift](App/Sources/plonk/LidSleep.swift).

**The checkable half of this page is checked.** A claim nobody verifies goes
stale on its own: not by anyone lying, but by a later commit adding a host, a
dependency or an entitlement while the page that promised otherwise sits there
unread. So the statements on this page that a script can settle are settled by
one, [scripts/check-security-claims.sh](scripts/check-security-claims.sh), on
every pull request. It fails the build if the app grows a Swift dependency or a
second network host, if the npm side gains a fifth, if the control port moves,
or if the token stops being created with `O_EXCL`, `O_NOFOLLOW` and mode 600.
The two claims about the signed bundle, empty entitlements and the hardened
runtime, are checked in [scripts/build.sh](scripts/build.sh) immediately after
signing, using the same two commands printed above. None of that says the code
is harmless. It says this page and the code cannot drift apart quietly.

**It does start at login, and it turns that on by itself.** A menu bar app that
is not there after a reboot is not much of a menu bar app, so the first launch
registers Plonk as a login item. It does that the supported way —
`SMAppService.mainApp`, the API that puts a visible entry in System Settings >
General > Login Items, which you can revoke there — and nothing outside the
bundle is written to do it. The toggle, **Launch at login**, is on Plonk's own
Home page and in Settings > General, and turning it off unregisters immediately.
It is called out here because a login item you did not ask for is a fair thing
to be annoyed about, not because it hides anywhere.

Uninstalling is quitting Plonk, dragging it to the trash, and deleting
`~/Library/Application Support/Plonk/`. Nothing survives that.

## Where the build came from

Releases are built, signed and packaged by
[the release workflow](.github/workflows/release.yml) on GitHub's runners, never
on a laptop, and leave with a provenance attestation GitHub signs. That is what
connects the zip you downloaded to a commit you can read:

```sh
gh attestation verify Plonk-<version>.zip -R ostapondo/plonk
```

It prints the commit, the workflow file and the run that produced the archive. A
build made by anyone else, or from a source tree that is not this repository,
cannot produce that statement.

Releases up to and including 0.0.4 predate this: they were built and zipped on a
laptop and carry no attestation, so the command above fails on them. Nothing can
be done about that retroactively — an attestation is a statement about a build
that happened, and those builds happened somewhere nobody can check.

The MCP server is published the same way, so `npx -y plonk-mcp` is checkable too:

```sh
npm view plonk-mcp dist.attestations
```

npmjs.com shows the same thing as a "Provenance" panel on the package page,
naming the commit and the workflow run the tarball was built by.

There is no publish token for `plonk-mcp` anywhere — not in a secret, not on a
laptop. npm is told to trust this repository's release workflow directly and
authenticates it by the identity GitHub mints for each run, so the credential
that would let someone else publish under that name does not exist.

**What this does not cover.** Attestations say where a binary came from, not
that its source is harmless — that part is still reading the code, and there is
not much of it: ~36,000 lines of Swift and ~2,300 of TypeScript, with no
third-party Swift dependencies at all
([Package.swift](App/Package.swift)) and four on the npm side: the official MCP
SDK, zod, and the two halves of QuickJS, `quickjs-emscripten-core` and
`@jitl/quickjs-wasmfile-release-sync`. A Homebrew install checks the cask's sha256 but carries no
attestation of its own; verify the zip if you want the stronger statement.

## The signing certificate, and what it is not

Plonk is signed with a self-signed certificate called `Plonk Signing`. It is **not**
an Apple Developer ID and proves nothing about who wrote the app — Gatekeeper
does not trust it, which is why first launch needs one trip through System
Settings > Privacy & Security > **Open Anyway**.

What it does do is pin identity across versions. macOS ties your Accessibility
and Screen Recording grants to the signature, and Plonk installs an update only
when the new build satisfies the same designated requirement the running copy
carries. So the certificate is what makes "the update is from the same author as
the copy you already trusted" a checkable claim rather than a promise. The
requirement every release has to satisfy is committed to this repo, in
[scripts/release-requirement](scripts/release-requirement), and
[scripts/release.sh](scripts/release.sh) refuses to ship a build that does not
match it.

That requirement changed once, at 0.0.5. Releases up to 0.0.4 were signed with
a key that lived only in one Mac's keychain and could not be got back out of
it, which made building releases anywhere else impossible. Anyone who installed
0.0.4 or earlier has to install 0.0.5 by hand and grant Accessibility and
Screen Recording once more; updates carry across from there on. It is the kind
of change that costs every user something, so it was made while there was
almost nobody to charge.

The private key lives in GitHub Actions secrets. Its worst case is worth stating
plainly: someone holding that key could sign a build that installed copies of
Plonk would accept as an update. There is no revocation for a self-signed
certificate. Attestations are the check that survives that — a build signed with
the key but not produced by this repository's workflow will not verify.

Notarization would remove the Gatekeeper warning and add Apple's own malware
scan on top. It requires a paid Apple Developer account, and Plonk does not have
one.

## The update path

This is the part of the app with the most reach, so here is every step it takes:

1. On launch and once a day it asks `api.github.com` for the latest release, and
   says nothing about you or this Mac beyond a `User-Agent` naming the app and
   its version; the language header is always English. No
   identifier, no account, no analytics. A check that failed because there was
   no network is retried once the network is back, and nothing else about the
   path is acted on. Turn off **Check automatically** in Settings > Updates
   and all of this stops happening unless you press **Check now**, agents
   included — they get a 409 rather than a connection opened
   on your behalf.
2. Nothing downloads until you press **Install and relaunch** there, or an agent
   calls `install_update`. The agent route needs the API token, and answers 409
   while the automatic check is off. The archive comes from the address in the
   answer to step 1, on GitHub's download hosts.
3. The archive's SHA-256 is checked against the digest GitHub published for that
   asset, before it is unpacked. This catches a download that arrived damaged or
   stale; it is not a defence against the feed itself lying, because both
   travel in the same response.
4. The unpacked bundle has to be Plonk, at the version that was offered.
5. It has to satisfy the running copy's designated requirement — the step above
   that matters, and the same test macOS applies to your permissions.
6. Only then is the bundle swapped, by a script that puts the old copy back if
   the swap fails.

Anything that fails a step is discarded and nothing is replaced.

## The local API

The HTTP API on `127.0.0.1:43917` is how an agent on your own machine drives the
app. Three things stand in front of it:

- It binds to loopback. Nothing off the machine can reach it.
- It refuses any request carrying headers a browser cannot suppress, so an open
  web page cannot drive your desktop:

```sh
curl -so /dev/null -w '%{http_code}\n' -H 'Origin: https://example.com' \
  http://127.0.0.1:43917/state
403
```

- Everything except `/ping` needs a token, written on first launch to
  `~/Library/Application Support/Plonk/token` with mode `600`. The MCP server
  and the `plonk` command read it themselves; you never handle it.

- If that file is not usable as a secret — owned by another user, not a plain
  file, or it will not stay readable by you alone — Plonk writes no token and
  answers nothing but `/ping`, with a `503` saying which file to look at. It
  fails closed on purpose: an app that cannot hold a secret is still holding
  Screen Recording, so the alternative would be handing that grant to anything
  on the machine that can open a socket. The Home page says so too.

```sh
curl -so /dev/null -w '%{http_code}\n' http://127.0.0.1:43917/state
401
```

Why a token, when the port was already unreachable from outside: Plonk holds
Screen Recording, and `/shot/capture` and `/shot/text` turn that grant into a
service. A local script with no Screen Recording of its own could take a
silent, full-screen capture, or read the words off your screen, by asking the
port. It can also name a window and be handed that one alone — including a
window buried under others, or sitting on a Space you are not looking at,
which no full-screen capture would have reached. macOS hands that permission
out one app at a time, and an open port handed Plonk's to anything running as
you. `/state` was the same shape more quietly: it lists the title of every
open window.

The screenshot picker dispatches shortcuts from key events delivered to its
focused canvas by AppKit. Plonk temporarily suspends its registered hotkeys
while the picker is open.

## The URL scheme

`plonk://execute-action?name=left-half` runs the same actions the hotkeys do,
so a Raycast script or a Stream Deck button can drive the app without one. It
is a second control surface and it does **not** carry the token above. That is
deliberate — a URL a user pastes into a Shortcuts action has nowhere to keep a
secret — but it means the guarantee here is narrower than the API's, and worth
stating rather than leaving to be discovered.

What it can reach: every action that has a keyboard shortcut, which is to say
window placement, zones, focus, the ruler, the screenshot picker and the
palette. Anything running as you can invoke those, and so can a web page,
behind the "Open in Plonk?" prompt the browser puts up first. Pinning a
screenshot has no action of its own: it happens only from Quick Actions, after
you choose the region.

What it cannot reach:

- **Nothing the API guards.** There is no URL for `/shot/capture`, `/shot/text`
  or `/state`, so the silent capture, the screen read and the window list stay
  behind the token. `capture-region` and `capture-text` open the interactive
  picker and wait for you to choose a region, the same as the shortcut does,
  and neither returns anything to the caller. `capture-text` does put what it
  read on the clipboard, which anything running as you can then read — the
  same as pressing `⌃⌥T`, but worth knowing about a surface a page can poke.
- **The microphone.** `voice` is push-to-talk and ends when the key comes back
  up, which a URL has no way of doing, so it is refused outright rather than
  started with nothing to stop it.
- **Settings, with one exception.** No action edits a preference, draws a zone
  set or touches a workspace. `zone-set-1` to `zone-set-9` do write one thing:
  which of your existing sets the screen under the cursor is wearing, the same
  as `⌃⌥⇧1`–`⌃⌥⇧9`. It is saved, so it outlives a restart. Nothing is created
  or deleted, and switching back is another URL.

The scheme is `plonk`. `rectangle` is also declared, so the app can answer the
URLs of the window manager many people are arriving from, but it does not take
that scheme unless you turn on **Answer rectangle:// URLs** in Settings > Keyboard,
and it hands it back to an installed Rectangle if it is ever handed it without
being asked. See [docs/from-rectangle.md](docs/from-rectangle.md).

Quitting does not turn it off. A URL scheme belongs to an installed bundle
rather than to a running process, so a `plonk://` URL launches the app and then
runs the action. Removing Plonk is what removes the scheme.

`/ping` stays open on purpose, so a client can tell a closed app from a stale
token. It answers whether Plonk is running and nothing else.

**Where this stops.** Anything that can read the token file is already running
as you, and could ask macOS for the screen directly instead of going through
Plonk. The token means reaching the port is no longer enough; it is not a
boundary against code that is already you. One limit worth naming:

- The token is a file, not a keychain item. Anything running as you reads it.

`plonk-mcp --http` holds that token, so it asks its own callers for it too:
`127.0.0.1:43918` refuses anything without the same `X-Plonk-Token` header, and
answers nothing at all when the file cannot be read. Otherwise running that
transport would have handed every local process the gate it had just been
given. The stdio transport the install instructions set up opens no port.

An agent drives Plonk by sending the MCP server a short script. The script runs
in QuickJS, a separate JavaScript engine compiled to WebAssembly, on a thread of
its own in the server's process. It is given the `plonk` functions and
`console`: no Node, no files, no network and no imports of its own. It is stopped
after 2 seconds of computing, or about a second later when the engine has to be
ended from outside. Its memory is capped at 64 MB and it can make 100 calls
([limits.ts](mcp/src/codemode/limits.ts)). That keeps a script from doing
anything Plonk itself cannot. It does not make what Plonk can do harmless: an
agent allowed to run scripts can move your windows, photograph your screen and
delete a saved workspace, and your client asks about the script rather than
about each step. Some of what it can ask for touches files or the
network: a screenshot is written to the path it names, text is read from an image
it names, and an update check has Plonk ask GitHub. Installing an update stays a
tool of its own. To be asked about
every function by name, start the server with `--tools`.

If something hostile is already running locally with your privileges, Plonk is
not the weakest thing it has access to. The token is there so it is not the
easiest, either.

**Active agent only**, on the Agents page, narrows it further: only the agent
you have made active can change anything, and everyone else gets a 409 on any
call that moves a window or edits config.

## Reporting a problem

Open an issue at https://github.com/ostapondo/plonk/issues. For anything you
would rather not post publicly, mark the issue with what you have found and ask
for a private channel before writing details, or email the address on
[ostapondo](https://github.com/ostapondo)'s GitHub profile.

Plonk is one person's project with no paid support and no bounty. What you will
get is an honest answer about whether it is real and when it is fixed.
