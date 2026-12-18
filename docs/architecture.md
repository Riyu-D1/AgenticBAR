# Architecture

AgenticBAR is a small menu-bar app. The Touch Bar is one presentation of the
same session list, not a separate product.

## Sessions

`SessionSource` is the extension point for a future agent. Devin in
Terminal.app is the only source today. `DevinProcessScanner` finds interactive
`devin` processes. `TerminalSnapshotReader` reads window titles and the visible
text of the selected tab. `DevinStateParser` and `DevinStatusLineParser` turn
that text into state, model, permission mode, and context usage.

`SessionTracker` owns ordering, selection, and completion detection.
`SessionRuntimeTracker` keeps a per-process working clock keyed by pid and tty.
It advances only while Devin is working or waiting, and it is not `ps` process
age. `CompletionStatsStore` and `WorkingTimeStore` persist opaque ids and
durations in `~/.agenticbar`. Task names and terminal text are not written.

Approval is explicit. Allow sends `1`, Always sends `4`, and Reject sends
Escape, and only after a click or a menu item. The app does not auto-approve.
Accessibility permission is requested at that moment, not at launch.

## Touch Bar

One tray item is registered with `NSTouchBarItem.addSystemTrayItem`. Its
Control Strip presence uses `DFRElementSetControlStripPresenceForIdentifier`,
the same private mechanism used by other menu-bar Touch Bar tools. The calls
live in `SystemModalTouchBar` and are looked up at runtime. If a macOS version
removes them, the app keeps the menu bar and does not rewrite Control Strip
settings.

Tapping the tray button presents the sessions with `presentSystemModalTouchBar`.
A third-party Control Strip item on this hardware does not expand an
`NSPopoverTouchBarItem`, and press-and-hold is not tracked, so the modal path
is the one that actually opens. The real brightness, volume, mute, and Siri
controls stay where macOS put them.

`TouchBarHardware` recognizes a Touch Bar display class, the `backlight-dfr`
registry name, or an Apple HID device whose product is a Touch Bar (on macOS
15, T2 Macs publish "Touch Bar Backlight" and do not publish `DFRDisplay`).
A trackpad or keyboard alone does not count. Macs
without a Touch Bar never register a tray item. `ctrl+opt+D` is registered
only when a Touch Bar can be driven. The menu item Open on Touch Bar is
disabled otherwise, and the menu says why.

The expanded bar uses `NSScrubber` for the session list, `NSButton` for
actions, and `NSTextField` for detail and stats. Motion is a slow opacity
breath while work is in progress, a slightly faster breath while approval is
waiting, a short fade between list and detail, and a small one-shot checkmark
when a session completes. Reduce Motion, or the Animations setting, makes
those static. `TouchBarAppearancePlanner` owns the mapping so it can be tested
without hardware.

`TrayPersistenceController` re-asserts the tray item after app switches, wake,
unlock, Control Strip changes, modal close, and a quiet heartbeat.

## Menu bar

The status item is the way in on every Mac. It lists sessions, focuses
Terminal, and, for a session waiting on approval, offers Allow, Always Allow,
and Reject. `ShellCopy` chooses the status line for pause, a Terminal
permission error, live sessions, a running Devin with nothing visible, a
missing Devin CLI, or simply waiting.

## Tests

Tests use Swift Testing. They cover parsing, tracking, stats, completion and
working-time persistence, hotkeys, tray appearance and motion limits, menu
copy, Devin CLI lookup, and Touch Bar availability. They do not need a Touch
Bar or a Devin account. `--render-previews` draws the same control factories
from fixture sessions and does not read Terminal.
