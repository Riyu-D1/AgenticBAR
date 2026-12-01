# AgenticBAR

**Devin CLI sessions, native to the MacBook Touch Bar.**

![Expanded Devin session bar](docs/images/expanded-one-session.png)

AgenticBAR leaves the real macOS Control Strip alone. It adds exactly one
small Devin tray button beside the system items. Tap that button and a native
system-modal bar expands across the Touch Bar; act on a session or let it time
out, and the normal strip comes back.

```
Control Strip, collapsed (only the last item is AgenticBAR)
… brightness · volume · mute · Siri · ⬡

Expanded while Devin is working
[x] [Build release · working · 30m]   1 running · swe-2.1-max
```

AgenticBAR never redraws brightness, volume, mute, Siri, or any other system
control. Those controls belong to macOS and remain exactly where macOS put
them.

## What it looks like

### The tray button

| Idle | Working | Approval |
|---|---|---|
| ![Idle tray button](docs/images/tray-idle.png) | ![Working tray button](docs/images/tray-working.png) | ![Approval tray button](docs/images/tray-approval.png) |

The button is a standard `NSButton` in the system tray. It is dim while quiet,
pulses gently while Devin works, turns amber when approval is needed, and uses
a small count badge when several sessions are running. macOS Reduce Motion
turns the pulse off.

![Tray button with several sessions](docs/images/tray-multi.png)

### Expanded: one session waiting for approval

![One-session expanded Touch Bar](docs/images/expanded-one-session.png)

The session segmented control shows the task, state, and elapsed time. Live
stats include the session counts and the model when the session process reports
one. Allow, Always, and Reject are standard Touch Bar `NSButton` controls.

### Expanded: three sessions

![Three-session expanded Touch Bar](docs/images/expanded-three-sessions.png)

Each session gets a native segment. Tapping a segment raises that session's
Terminal window, then the bar closes. Approval controls appear only when the
selected session is waiting.

The `x` at the left of the expanded bar is the native system-modal close
control in the real app. The preview represents that system affordance with a
standard `xmark` button because the actual close control is drawn by macOS,
not by AgenticBAR.

All renders use fixture task names and are drawn from the same control
factories used by the app. They contain no usernames, paths, window titles, or
real session content.

## How it works

1. A single tray item is registered with `NSTouchBarItem.addSystemTrayItem`.
2. Its visibility in the Control Strip is requested with
   `DFRElementSetControlStripPresenceForIdentifier`, the same private mechanism
   used by MTMR and Pock.
3. Tapping the item calls `presentSystemModalTouchBar` with the tray item's
   identifier. macOS supplies the modal close button.
4. The tray registration is re-asserted after app switches, wake, screen
   unlock, Control Strip presentation changes, modal close, and a quiet
   heartbeat. The key-value-observable `NSTouchBar.isVisible` property tells
   AgenticBAR when the system-owned close button dismissed the modal. macOS 15
   can otherwise forget third-party tray presence without a public notification.
5. The expanded bar closes immediately after a session or approval action, or
   automatically after eight seconds.
6. On pause or quit, AgenticBAR dismisses the modal bar and removes its tray
   item. It never writes Touch Bar preferences or customization settings.

The private API access is isolated in `Sources/AgenticBARCore/SystemModalTouchBar.swift` and is looked up at runtime. If a future macOS version removes it, AgenticBAR degrades to no Touch Bar UI rather than changing Control Strip settings.

### Expanded Control Strip mode

macOS does not show third-party mini-strip tray items while **Touch Bar shows**
is set to **Expanded Control Strip** (`PresentationModeGlobal =
fullControlStrip`). AgenticBAR therefore leaves the native expanded keys in
place and provides two other ways to open the temporary sessions view:

- press **ctrl+opt+D** anywhere (configurable), or
- choose **Open on Touch Bar** from the AgenticBAR menu bar menu.

The global shortcut uses Carbon `RegisterEventHotKey`; it does not require an
event tap, Input Monitoring permission, or any change to the native Control
Strip keys. The same menu item and shortcut also work in the normal
app-with-Control-Strip mode as a fallback when the tray item is unavailable.

## Native appearance

The Touch Bar HIG treats the Touch Bar as an input surface, so v2 avoids a
custom drawn strip. The expanded UI uses only:

- `NSSegmentedControl` for session pills
- `NSButton` for actions
- `NSTextField` for compact live stats
- SF Symbols, system fonts, system colors, and system tap feedback

The tray mark is the native SF Symbol `circle.hexagongrid` (with SF Symbol
fallbacks on older systems). Cognition publishes Devin brand assets at
[devin.ai/brand](https://devin.ai/brand), but AgenticBAR does not copy the
official Devin logo or imply affiliation; the SF Symbol keeps the control
native and unambiguous. AgenticBAR is not affiliated with, certified by, or
endorsed by Cognition.

## Features

- **One quiet tray button** — dim when idle, gently pulsing while work is active, amber when approval is waiting.
- **Count badge** — shown when multiple Devin sessions are running.
- **Native session segments** — task name, state, and elapsed time for each session.
- **Live stats** — running, waiting, and done counts, plus the model when reported by the session process.
- **Correct-window activation** — tapping a session raises the matching Terminal window and tab.
- **Explicit approvals only** — Allow sends `1`, Always sends `4`, and Reject sends Escape. AgenticBAR never auto-approves.
- **Auto-collapsing modal** — closes after an action or after eight seconds without interaction.
- **Reduce Motion respected** — working state becomes static instead of pulsing.
- **Persistent tray registration** — re-asserted after app switches, wake, unlock, strip transitions, and modal close.
- **Expanded Control Strip fallback** — `ctrl+opt+D` or the menu bar item opens sessions without replacing native keys.
- **System strip untouched** — no fake media keys, no copied brightness/volume/mute controls, no preference rewrites.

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

The app lives in the menu bar and has no Dock icon. Its menu provides **Open on Touch Bar**, **Pause**, **Launch at Login**, **Open Config Folder**, and **Quit**.

## Permissions and why they are needed

macOS may ask for two kinds of permission:

1. **Accessibility** — required to post key events only when you tap Allow, Always, or Reject.
2. **Automation permission for Terminal** — required to read Terminal window titles and the visible text of the selected tab, and to raise the correct Terminal window when you tap a session.

The Terminal read is limited to window metadata and visible buffer text. AgenticBAR does not write to Terminal through AppleScript. Approval keystrokes are sent only after the corresponding Touch Bar button is pressed.

If a permission prompt is missed, enable AgenticBAR in System Settings under **Privacy & Security → Accessibility** and **Privacy & Security → Automation**, then quit and reopen the app.

## Configuration

On first launch AgenticBAR creates:

```text
~/.agenticbar/config.json
```

Example:

```json
{
  "openTouchBarHotKey": "ctrl+opt+D",
  "pollIntervalSeconds": 1
}
```

`pollIntervalSeconds` is clamped to at least one second; idle periods automatically back off to reduce CPU use. `openTouchBarHotKey` accepts modifier names `ctrl`, `opt`, `cmd`, and `shift` plus a letter, digit, function key, or a named key such as `space`; invalid values fall back to `ctrl+opt+D`. A v1 `rightSideControls` key, if present in an old config file, is ignored because v2 never replaces or reimplements the system Control Strip.

## Preview renders

The files in `docs/images` can be regenerated with the checked-in fixture views:

```sh
swift build
.build/debug/AgenticBAR --render-previews docs/images
```

`--render-previews` is a development-only mode. It does not read Terminal, does not present a Touch Bar, and does not use real session data.

## Uninstall

```sh
make uninstall
```

This quits AgenticBAR if it is running and removes `~/Applications/AgenticBAR.app`. It deliberately leaves `~/.agenticbar` in place so user configuration is not destroyed; delete that folder manually if you do not want to keep it.

## Architecture

The app is intentionally small:

- `SessionSource` is the extension point for future agents. Devin Terminal support implements this protocol; a future Grok source can be added without changing the Touch Bar layer.
- `DevinProcessScanner`, `TerminalSnapshotReader`, and `DevinStateParser` detect sessions and classify visible Terminal state.
- `SessionTracker` owns ordering, selection, approval-target selection, and the short-lived done state.
- `TouchBarAppearancePlanner` maps session state to tray appearance declaratively and is unit-tested, including Reduce Motion behavior.
- `TouchBarExpansionStateMachine` owns expand, action-close, timeout, and empty-session collapse behavior.
- `TrayPersistenceController` maps app-switch, wake, unlock, strip-transition, modal-close, and heartbeat triggers to idempotent tray re-assertion.
- `TouchBarPresentationModeReader` reads (but never writes) the system `PresentationModeGlobal` value so expanded-Control-Strip transitions are recognized.
- `GlobalHotKeyController` registers the configurable fallback shortcut through Carbon rather than an accessibility event tap.
- `SystemTrayTouchBarController` owns exactly one system-tray item.
- `ExpandedTouchBarController` owns the temporary native system-modal bar.
- `TrayButtonFactory` and `ExpandedControlFactory` build the real controls shared by the live Touch Bar and the offscreen renderer.
- `KeySender` posts approval key events only in response to user taps.

Tests use Swift Testing because Xcode Command Line Tools do not include XCTest. They cover config normalization, hotkey parsing, process parsing, window-title parsing, state parsing, Terminal snapshot decoding, session tracking, tray appearance mapping, expand/collapse behavior, and every tray re-assertion trigger without requiring Touch Bar hardware.

## Human verification

Parsing, packaging, appearance mapping, expand/collapse logic, hotkey parsing, re-assertion routing, and process behavior are covered by automated tests and smoke checks. The exact feel of the tray pulse, segmented-control selection, native close button, global shortcut, and physical Touch Bar presentation should still be checked once on real hardware.
