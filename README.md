# AgenticBAR

![AgenticBAR working animation](docs/images/working.gif)

**Devin CLI sessions on your MacBook's Touch Bar.**

When a Devin session is running in Terminal, the Touch Bar becomes a small
mission-control strip:

```
┌─────┬────┬─────────────────────┬────────────────────────────────────────┐
│ esc │ ⬡  │ ● Migration tests   │              brightness · volume · mute │
└─────┴────┴─────────────────────┴────────────────────────────────────────┘
```

And when Devin asks for permission, the answers move onto the bar:

```
┌─────┬────┬───────────────────┬─────────┬─────────┬────────┐
│ esc │ ⬡  │ ● Run migration   │  Allow  │ Always  │ Reject │
└─────┴────┴───────────────────┴─────────┴─────────┴────────┘
```

When the session ends, or AgenticBAR is paused or quits, the normal Control
Strip comes back unchanged.

## What it looks like

### Idle

![Idle Touch Bar render](docs/images/idle.png)

A quiet green pill means Devin is sitting at its prompt.

### Working

![Working Touch Bar render](docs/images/working.png)

The orange pill shimmers gently while the agent mark breathes.

![Working Touch Bar animation](docs/images/working.gif)

Working animation: a slow breathing mark and a subtle pill shimmer.

### Several sessions

![Multi-session Touch Bar render](docs/images/multi-session.png)

Each Terminal session gets its own pill; tap to cycle focus and long-press to raise its window.

### Approval

![Approval Touch Bar render](docs/images/approval.png)

The mark turns amber and the approval actions take over the center of the bar.

![Approval Touch Bar animation](docs/images/approval.gif)

Approval animation: the amber pulse starts as Allow, Always, and Reject slide in.

### Done

![Done Touch Bar animation](docs/images/done.gif)

Done animation: a one-shot check flourish, then everything settles.

All images are rendered at the Touch Bar's 2170×60 pixel size from the same
AppKit views the app puts on the bar. Fixture task names are deliberately
generic and do not come from a real machine.

## Features

- **Persistent esc** — always the leftmost control, because this keyboard has no physical Esc key.
- **Session pills** — orange while working, red while waiting for approval, teal briefly when done, and green when idle.
- **Approval controls** — Allow sends `1`, Always sends `4`, and Reject sends Escape, matching Devin CLI's keyboard prompt. AgenticBAR never auto-approves anything.
- **Correct-window targeting** — AgenticBAR raises the matching Terminal window and selects the session's tab before sending a key.
- **System controls stay pinned** — brightness down/up, volume down/up, and mute remain at the right edge.
- **Gentle motion** — Core Animation only, capped below 30 fps. macOS Reduce Motion produces static states.
- **Multiple sessions** — tap a pill to cycle focus; long-press a pill to bring that Terminal window forward.
- **Your Control Strip is untouched** — no Touch Bar defaults or settings are written.

## The agent mark

The small hexagonal mark is original artwork drawn in code for AgenticBAR.
Cognition publishes official Devin brand assets at [devin.ai/brand](https://devin.ai/brand), but Cognition's trademark terms are narrow and do not allow implied endorsement. Because AgenticBAR is an independent public project, this repository does **not** copy the official Devin logo or logo files.

The mark's three open, linked hexagons are merely inspired by the geometric visual language of coding agents. It is not an official Devin logo, and AgenticBAR is not affiliated with, certified by, or endorsed by Cognition.

## Requirements

- macOS 13 or later on a Mac with a Touch Bar
- Xcode Command Line Tools
- Terminal.app
- Devin CLI

No Xcode project is required. The package uses Swift Package Manager and supports Intel Macs.

## Build, test, and install

```sh
make build
make test
make install
```

`make install` copies `AgenticBAR.app` to `~/Applications`. Start it with:

```sh
open ~/Applications/AgenticBAR.app
```

The app lives in the menu bar and has no Dock icon. Its menu provides **Pause**, **Launch at Login**, **Open Config Folder**, and **Quit**.

For development, `make build` also creates `.build/release/AgenticBAR.app` without installing it.

## Permissions and why they are needed

macOS will ask for two kinds of permission on first use:

1. **Accessibility** — required to post key events. AgenticBAR uses this only when a Touch Bar control is tapped: Esc, approval responses, brightness, volume, and mute.
2. **Automation permission for Terminal** — required to read Terminal window titles, the visible text of the selected tab, and to raise the correct Terminal window before sending approval keys.

The Terminal read is limited to window metadata and visible buffer text. AgenticBAR does not write to Terminal through AppleScript. Keystrokes are sent only after the corresponding Touch Bar button is pressed.

If a permission prompt is missed, enable AgenticBAR in System Settings under **Privacy & Security → Accessibility** and **Privacy & Security → Automation**, then quit and reopen the app.

## Control Strip behavior

AgenticBAR uses the same system-modal Touch Bar presentation mechanism used by Touch Bar utilities such as Pock and MTMR. The runtime-only access is isolated in `Sources/AgenticBARCore/SystemModalTouchBar.swift`.

The app does **not** write Touch Bar preferences, does **not** change `com.apple.touchbar.agent`, and does **not** customize the owner's Control Strip. It only presents its modal bar while a Devin session exists and dismisses that bar when sessions end, the app is paused, or the app terminates. If the process crashes, the modal presentation disappears with the process and macOS restores the normal strip.

## Configuration

On first launch AgenticBAR creates:

```text
~/.agenticbar/config.json
```

Example:

```json
{
  "pollIntervalSeconds": 1,
  "rightSideControls": [
    "brightnessDown",
    "brightnessUp",
    "volumeDown",
    "volumeUp",
    "mute"
  ]
}
```

`rightSideControls` chooses which system controls are pinned at the right edge. Their order is fixed to match the normal Control Strip. `pollIntervalSeconds` is clamped to at least one second; idle periods automatically back off to reduce CPU use.

The config file is user data and is not stored in this repository.

## Preview renders

The files in `docs/images` can be regenerated with the checked-in fixture views:

```sh
swift build
.build/debug/AgenticBAR --render-previews docs/images
```

`--render-previews` is a development-only mode. It does not read Terminal, does not present a Touch Bar, and does not use any real session data.

## Uninstall

```sh
make uninstall
```

This quits AgenticBAR if it is running and removes `~/Applications/AgenticBAR.app`. It deliberately leaves `~/.agenticbar` in place so user configuration is not destroyed; delete that folder manually if you do not want to keep it.

## Architecture

The app is intentionally small:

- `SessionSource` is the extension point for future agents. Devin Terminal support implements this protocol; a future Grok source can be added without changing the Touch Bar layer.
- `DevinProcessScanner`, `TerminalSnapshotReader`, and `DevinStateParser` detect sessions and classify visible Terminal state.
- `SessionTracker` owns ordering, focus cycling, approval-target selection, and the short lived done state.
- `TouchBarAnimationPlanner` maps session state to motion declaratively and is unit-tested, including Reduce Motion behavior.
- `TouchBarViewFactory` builds the real controls shared by the live Touch Bar and the offscreen renderer.
- `KeySender` and `MediaKeySender` post key events only in response to user taps.

Tests use Swift Testing because Xcode Command Line Tools do not include XCTest. They cover config normalization, process parsing, window-title parsing, state parsing, Terminal snapshot decoding, session tracking, and animation planning without requiring Touch Bar hardware.

## Human verification

Parsing, packaging, motion mapping, and process behavior are covered by automated tests and smoke checks. The exact feel of the shimmer, long-press gesture, approval slide-in, and physical Touch Bar presentation should still be checked once on real hardware.
