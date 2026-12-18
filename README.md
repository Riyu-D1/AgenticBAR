# AgenticBAR

**Devin CLI sessions, native to the MacBook Touch Bar.**

![Native expand, detail, and completion flow](docs/images/native-flow.gif)

![Expanded Devin session bar](docs/images/expanded-list-three-sessions.png)

AgenticBAR leaves the real macOS Control Strip alone. It adds exactly one
small Devin tray button beside the system items. Tap that button and a native
system-modal bar expands across the Touch Bar; act on a session or let it time
out, and the normal strip comes back.

```
Control Strip, collapsed (only the last item is AgenticBAR)
… brightness · volume · mute · Siri · ⬡

Expanded while Devin is working
[x] [● Build release · 30m] [● Review API patch · 8m]   1 running · 0 waiting · 1 done today · 38m working · SWE-2.1 Max · bypass · ctx 174k/262k 66%

Session detail
[‹] Stabilize the migration test suite
    Waiting for approval · 12m · Waiting to run migration tests · SWE-2.1 Max · bypass · ctx 174k/262k 66%   [Open Terminal] [Allow] [Always] [Reject]   1 running · 0 waiting · 1 done today · 38m working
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
breathes slowly while Devin works, pulses amber when approval is needed, and
uses a small count badge when several sessions are running. A completion makes
the mark flash a one-shot SF Symbol checkmark and, when the machine supports
it, a soft haptic. macOS Reduce Motion turns the movement off.

![Tray button with several sessions](docs/images/tray-multi.png)

![Tray button after completion](docs/images/tray-done.png)

### Expanded: session list

![One-session expanded Touch Bar](docs/images/expanded-list-one-session.png)

![Three-session expanded Touch Bar](docs/images/expanded-list-three-sessions.png)

![Expanded session statistics cluster](docs/images/expanded-stats.png)

The list is a native `NSScrubber` with momentum, overflow indicators, rounded
selection, and animated insertion/removal. Each item uses SF Symbols with
hierarchical colour (blue working, amber waiting, green done, red error),
rounded numeric elapsed time, and a middle-truncated task name. The stats
cluster shows running, waiting, done today, total working time, the live model
and permission mode, and context-window usage — all parsed from Devin's own
status line. It sizes to its content at high visibility priority so it stays
visible on both the list and the detail page.

### Expanded: session detail

![Session detail Touch Bar](docs/images/expanded-detail.png)

Tapping a session pill drills into detail. The detail view shows the task,
state, working time, latest visible action or step, model, permission mode,
and context usage. **Open
Terminal** raises the correct Terminal window; Allow, Always, and Reject
appear when that session is waiting, alongside a copy-task control. Long-press
a session scrubber item to open the same quick-action detail surface. The
leading control changes from `x` to `‹` for back, Escape closes the modal,
and tapping the tray pill toggles it closed too. The Control Strip tray pill
uses the system-delivered `NSButton` action alone; press-and-hold peek is not
implemented because physical Control Strip delivery does not expose reliable
press tracking to third-party tray items.

### Empty and error states

![Empty expanded Touch Bar](docs/images/expanded-empty.png)

![Devin not found expanded Touch Bar](docs/images/expanded-devin-not-found.png)

![Error expanded Touch Bar](docs/images/expanded-error.png)

The empty, Devin-not-found, and permission/error states use short friendly
text rather than a blank bar.

The preview layout represents the system-modal ordering with the same control
factories used by the app. All renders use fixture task names and contain no
usernames, paths, window titles, or real session content.

## How it works

1. A single tray item is registered with `NSTouchBarItem.addSystemTrayItem`.
2. Its visibility in the Control Strip is requested with
   `DFRElementSetControlStripPresenceForIdentifier`, the same private mechanism
   used by MTMR and Pock.
3. Tapping the item pins the sessions bar open or toggles it closed through a
   real `NSButton` target/action. Because third-party Control Strip items
   cannot use an `NSPopoverTouchBarItem` as a system-tray popover on this
   hardware, the app uses `presentSystemModalTouchBar` for expansion.
4. The tray registration is re-asserted after app switches, wake, screen
   unlock, Control Strip presentation changes, modal close, and a quiet
   heartbeat. The key-value-observable `NSTouchBar.isVisible` property tells
   AgenticBAR when the system-owned close button dismissed the modal. macOS 15
   can otherwise forget third-party tray presence without a public notification.
5. The expanded bar uses a lightweight fade when opening, closing, and moving
   between list and detail. It closes immediately after Open Terminal or an
   approval action, or automatically after a configurable idle interval
   (eight seconds by default). The idle timer pauses while any session is
   waiting for approval; times refresh once per second only while visible.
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

- `NSScrubber` and `NSScrubberItemView` for session picking and momentum
- `NSButton` for close/back, detail actions, and the tray
- `NSTextField` for detail text and compact live stats
- Core Animation layers for breath, pulse, completion, and fades
- SF Symbols with hierarchical colour, system fonts, rounded numeric type,
  system colors, and system tap feedback

The tray mark is the native SF Symbol `circle.hexagongrid` (with SF Symbol
fallbacks on older systems). Cognition publishes Devin brand assets at
[devin.ai/brand](https://devin.ai/brand), but AgenticBAR does not copy the
official Devin logo or imply affiliation; the SF Symbol keeps the control
native and unambiguous. AgenticBAR is not affiliated with, certified by, or
endorsed by Cognition.

## Features

- **One quiet tray button** — dim when idle, gently pulsing while work is active, amber when approval is waiting.
- **Count badge** — shown when multiple Devin sessions are running.
- **Native session scrubber** — momentum, selection, animated insertion/removal, SF Symbol state, elapsed time, and long-press quick actions.
- **Session detail navigation** — tap a pill for task/state/elapsed/latest step/model, then use back, Escape, close, or the tray pill.
- **Truthful working time** — a per-process clock keyed by pid+tty that advances only while Devin is working or waiting, seeded from Devin's own turn timer when visible, paused at the prompt, and persisted across relaunches in `~/.agenticbar` (opaque ids and times only). Never `ps` process age.
- **Truthful completions** — done-today counts a process only when it exits after working or the TUI reports a finished run, never when a live session returns to its prompt, and never the same pid twice.
- **Live stats** — running, waiting, persistent done-today count, total working time, plus the live model, permission mode, and context usage parsed from Devin's status line (argv `--model` is only a fallback).
- **Correct-window activation** — Open Terminal raises the matching Terminal window and tab.
- **Explicit approvals only** — Allow sends `1`, Always sends `4`, and Reject sends Escape. AgenticBAR never auto-approves.
- **Auto-collapsing modal** — configurable idle close, paused while approval is waiting.
- **Reduce Motion respected** — breathing, pulsing, flourish movement, and fades become static.
- **Friendly fallback states** — empty, Devin-not-found, and permission/error messages instead of blank UI.
- **Persistent tray registration** — re-asserted after app switches, wake, unlock, strip transitions, and modal close.
- **Expanded Control Strip fallback** — `ctrl+opt+D` or the menu bar item opens sessions without replacing native keys.
- **Mac shell polish** — state-aware menu-bar symbol, sessions/stats menu, SwiftUI settings, standard About panel, launch-at-login control, and an original macOS-style asset-catalog app icon.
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

The app lives in the menu bar and has no Dock icon. Its state-aware menu shows
live sessions and statistics, **Open on Touch Bar**, **Settings…**, **About
AgenticBAR**, **Pause**, **Launch at Login**, **Open Config Folder**, and
**Quit**. Settings provides the open shortcut, auto-close interval, animation
preference, and launch at login.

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
  "expandedAutoCloseSeconds": 8,
  "openTouchBarHotKey": "ctrl+opt+D",
  "pollIntervalSeconds": 1
}
```

`pollIntervalSeconds` is clamped to at least one second; idle periods automatically back off to reduce CPU use. `expandedAutoCloseSeconds` is clamped to 3–60 seconds and defaults to 8. `openTouchBarHotKey` accepts modifier names `ctrl`, `opt`, `cmd`, and `shift` plus a letter, digit, function key, or a named key such as `space`; invalid values fall back to `ctrl+opt+D`. A v1 `rightSideControls` key, if present in an old config file, is ignored because v2 never replaces or reimplements the system Control Strip.

Completion statistics persist only opaque session identifiers and timestamps in `~/.agenticbar/completions.json` so "done today" survives relaunch; task names and Terminal contents are never persisted.

## Preview renders

The files in `docs/images` can be regenerated with the checked-in fixture views:

```sh
swift build
.build/debug/AgenticBAR --render-previews docs/images
```

`--render-previews` is a development-only mode. It does not read Terminal, does not present a Touch Bar, and does not use real session data. `--cpu-probe idle|expanded <seconds>` is the matching fixture-only power probe used for PR measurements; it does not read Terminal or real sessions.

## Uninstall

```sh
make uninstall
```

This quits AgenticBAR if it is running and removes `~/Applications/AgenticBAR.app`. It deliberately leaves `~/.agenticbar` in place so user configuration is not destroyed; delete that folder manually if you do not want to keep it.

## Architecture

The app is intentionally small:

- `SessionSource` is the extension point for future agents. Devin Terminal support implements this protocol; a future Grok source can be added without changing the Touch Bar layer.
- `DevinProcessScanner`, `TerminalSnapshotReader`, and `DevinStateParser` detect sessions and classify visible Terminal state.
- `SessionTracker` owns ordering, selection, approval-target selection, completion detection, and the short-lived done state.
- `SessionStatsPlanner` and `CompletionStatsStore` compute and persist done-today statistics without storing task content.
- `TouchBarAppearancePlanner` maps session state to tray appearance declaratively and is unit-tested, including Reduce Motion behavior.
- `TouchBarExpansionStateMachine` owns expand, list/detail navigation, back, interaction-reset, action-close, timeout, and approval-paused idle behavior.
- `TrayPersistenceController` maps app-switch, wake, unlock, strip-transition, modal-close, and heartbeat triggers to idempotent tray re-assertion.
- `TouchBarPresentationModeReader` reads (but never writes) the system `PresentationModeGlobal` value so expanded-Control-Strip transitions are recognized.
- `GlobalHotKeyController` registers the configurable fallback shortcut through Carbon rather than an accessibility event tap.
- `SystemTrayTouchBarController` owns exactly one system-tray item.
- `ExpandedTouchBarController` owns the temporary native system-modal bar.
- `TrayButtonFactory` and `ExpandedControlFactory` build the real controls shared by the live Touch Bar and the offscreen renderer.
- `KeySender` posts approval key events only in response to user taps.

Tests use Swift Testing because Xcode Command Line Tools do not include XCTest. They cover config normalization, hotkey parsing, process parsing, window-title parsing, state/activity parsing, Terminal snapshot decoding, session tracking, stats maths, completion persistence, tray appearance and animation mapping, list/detail/back/auto-collapse behavior, and every tray re-assertion trigger without requiring Touch Bar hardware.

## Human verification

Parsing, packaging, appearance and animation mapping, list/detail navigation, stats maths, hotkey parsing, re-assertion routing, and process behavior are covered by automated tests and smoke checks. The exact feel of the tray breathing, completion haptic, Escape replacement, and physical Touch Bar presentation should still be checked once on real hardware.
