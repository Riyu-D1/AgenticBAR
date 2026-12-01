# AgenticBAR

AgenticBAR is a small macOS menu-bar companion for interactive [Devin CLI](https://devin.ai/) sessions running in Terminal.app. It is designed for Touch Bar MacBook Pros whose Touch Bar is configured to show the expanded Control Strip.

While at least one Devin session is active, AgenticBAR presents a system-modal Touch Bar with:

- a persistent **esc** key at the left edge;
- one status pill per Devin session, colored by state:
  - orange: working;
  - red: waiting for approval;
  - green: idle or done;
- **Allow**, **Always**, and **Reject** buttons while Devin is asking for tool approval;
- brightness down/up, volume down/up, and mute controls at the right edge.

Tap a session pill to move focus between sessions. Long-press a pill to bring that Terminal window forward. Approval buttons activate the matching Terminal window and send the same keys documented by Devin's prompt: `1` for once, `4` for always, or `esc` to reject. AgenticBAR never auto-approves anything.

When no Devin session is active, when the app is paused, or when the app quits, the modal bar is dismissed and the normal Control Strip returns.

## Requirements

- macOS 13 or later on a Mac with a Touch Bar;
- Xcode Command Line Tools;
- Terminal.app;
- Devin CLI.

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

## Uninstall

```sh
make uninstall
```

This quits AgenticBAR if it is running and removes `~/Applications/AgenticBAR.app`. It deliberately leaves `~/.agenticbar` in place so user configuration is not destroyed; delete that folder manually if you do not want to keep it.

## Architecture

The app is intentionally small:

- `SessionSource` is the extension point for future agents. Devin Terminal support implements this protocol; a future Grok source can be added without changing the Touch Bar layer.
- `DevinProcessScanner`, `TerminalSnapshotReader`, and `DevinStateParser` detect sessions and classify visible Terminal state.
- `SessionTracker` owns ordering, focus cycling, and approval-target selection.
- `TouchBarController` owns presentation and control callbacks.
- `KeySender` and `MediaKeySender` post key events only in response to user taps.

Tests use Swift Testing because Xcode Command Line Tools do not include XCTest. They cover config normalization, process parsing, window-title parsing, state parsing, Terminal snapshot decoding, and session tracking without requiring Touch Bar hardware.

## Human verification

Parsing, packaging, and process behavior are covered by automated tests and smoke checks, but the visual arrangement, long-press feel, and actual system-modal Touch Bar presentation should still be checked once on physical Touch Bar hardware.
