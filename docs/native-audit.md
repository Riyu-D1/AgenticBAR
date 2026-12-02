# Native Touch Bar audit

Audit date: 2026-12-02. Hardware used for the live checks: 2018 13-inch
MacBook Pro, macOS 15.x, Intel. Fixture captures are 2170x60 px, so one Touch
Bar point is two pixels.

This audit compares the current AgenticBAR expanded bar with Apple's Control
Strip, system-modal close treatment, Apple popover/scrubber behaviour described
in the Touch Bar HIG and WWDC Touch Bar sessions, and the documented behaviour
of `NSPopoverTouchBarItem`, `NSScrubber`, `NSScrubberFlowLayout`, AppKit Touch
Bar convenience controls, and SF Symbols.

## Reference measurements and behaviour

| Area | Apple/native reference | What matters for AgenticBAR |
|---|---|---|
| Bar height | 30 pt (60 px at 2x). Full-height Control Strip items use the full 30 pt; controls inside an expanded/modal region are normally about 24 pt high. | Keep the tray control full height; keep expanded controls at 24 pt and vertically centred. |
| Corners | Small, continuous-looking radii: roughly 5-7 pt on expanded controls and a larger but still compact radius on the tray item. | Do not draw custom chrome or rectangular buttons with mismatched radii. Use AppKit's Touch Bar convenience controls. |
| Gaps | System modal controls use compact but consistent gaps, about 6-8 pt. The leading close affordance is visually separate from content. | Use one spacing constant, avoid wide empty regions, and do not crowd the trailing stats. |
| Type | SF Pro. Primary Touch Bar labels are about 11-12 pt, usually medium/semibold for titles; secondary statistics are smaller and use secondary colour. Numeric readouts benefit from monospaced/rounded digits. | Use system fonts and rounded/monospaced numeric styles instead of ad-hoc sizes. |
| Symbols | SF Symbols with matching point size, scale and weight; hierarchical or palette rendering when colour is needed. macOS 15 also supports variable-value symbols. | Use configured SF Symbols rather than colored text dots, hand-drawn badges, or one-off bitmap tinting. |
| Tap state | AppKit convenience `NSButton`, `NSSegmentedControl`, popover items and scrubber items provide the system press/highlight appearance. | Avoid custom views for interactive chrome where a native control exists. |
| Scrubbers | `NSScrubber` supplies touch tracking, fixed/free modes, item alignment, momentum, selection background, insertion/removal animation and additional-content indicators. Safari/Photos-style pickers glide and settle rather than jumping. | Sessions belong in a scrubber, not a row of buttons. Use `.free`, deliberate selection, rounded selection background, flow layout and visible overflow indicators. |
| Popovers | `NSPopoverTouchBarItem` is the native two-state expansion control. Tap pins the popover open; press-and-hold can show a lightweight transient peek that closes on release. The popover takes over the app region with system animation and close treatment. | Use a popover item rather than approximating expansion with a manually presented modal whenever the tray item is available. Keep programmatic system-modal presentation only as a fallback for hotkeys/full-Control-Strip mode. |
| Press-and-hold | Apple's guidance limits press-and-hold content to simple controls because complex popovers are awkward while the finger is down. | Use press-and-hold for a compact session picker/peek only; use the pinned view for detail and approvals. |
| Motion | WWDC guidance: the Touch Bar is an input surface, not a display; animation should be tied to input, subtle, interruptible and updatable. Scrubber momentum is physical. Popover expansion is system-provided. | Remove mechanical looping wherever possible. Prefer system popover/scrubber motion, small spring-like opacity/scale transitions and one-shot symbol feedback. |
| Close/dismiss | System popovers supply close behaviour. Custom modal bars need an obvious leading close/back control and Escape replacement. | Do not duplicate equivalent close controls. In a pinned popover rely on the system close where present; in fallback modal presentation keep the in-bar close/back. |

## Current AgenticBAR gaps

The live fixture capture before this pass (`expanded-list-three-sessions`) shows:

1. **Two competing escape/close affordances.** The replacement `esc` tile and
   the custom `x` button appear side by side. Apple's treatment has one clear
   modal exit, with back shown only inside detail navigation.
2. **Sessions are masquerading as a picker.** They are individual buttons in a
   fixed stack. They do not have scrubber momentum, edge indicators, native
   insertion/removal animation or the rounded scrubber selection treatment.
3. **Custom state chrome is too literal.** Separate dot and progress strip
   subviews are manually overlaid on buttons. They are visually useful, but
   they do not look like Apple's scrubber items and can desynchronise during
   layout. State should be carried by configured SF Symbols and concise text in
   a scrubber item view.
4. **The press feedback is inconsistent.** Plain buttons, overlaid subviews,
   and custom selection outlines do not share one native press/highlight
   language.
5. **Expansion is manually simulated.** The current system-modal presentation
   plus fade is close, but it does not provide `NSPopoverTouchBarItem`'s tap-to-
   pin and press-and-hold-to-peek interaction model. It also requires us to own
   too much close/escape behaviour.
6. **Motion is mechanical.** Infinite opacity loops and one-off fades do not
   morph between states. The tray needs subtler spring-like transitions and a
   one-shot completion bounce; continuous animation must stop while hidden,
   idle, Reduce Motion is enabled, or animations are disabled.
7. **Typography is close but not exact.** Some labels are too small or use
   ordinary numerals. Rounded/monospaced digits would stabilize elapsed times
   and stats.
8. **No quick-action vocabulary.** Long-press on a session does not expose
   Focus Terminal, approval actions or Copy task name.
9. **The Mac shell is unfinished.** The menu bar item is static and the menu is
   only commands. There is no native settings UI, no sessions/stats menu
   content, no proper About presentation, and no real application icon.

## Design corrections for this pass

1. Replace the fixed session stack with an `NSScrubber` using
   `NSScrubberFlowLayout`, `.free` mode, deliberate selection, rounded selection
   background, leading alignment and additional-content indicators. Session
   item views use system fonts, configured SF Symbols, and stable fixed-height
   layout. Data updates are diffed and applied through scrubber insertion,
   removal and reload APIs.
2. Introduce a native `NSPopoverTouchBarItem` as the tray expansion when the
   tray item is available. Tap pins open; press-and-hold presents a compact
   peek/picker. Keep the existing private system-modal path only for the global
   hotkey/menu fallback in Expanded Control Strip mode or if popover expansion
   is unavailable.
3. Keep one exit model per presentation: native popover close in pinned native
   popover mode; explicit close/back plus Escape replacement in fallback modal
   mode.
4. Use hierarchical/palette SF Symbol configurations and variable-value symbols
   when available on macOS 15. Use symbol state (for example waveform/progress)
   rather than colored unicode or hand-drawn state chrome. Preserve color
   semantics: blue working, amber waiting, green done, red error.
5. Make motion subtle and interruptible: system popover/scrubber animation
   first; short opacity/scale spring-like transitions for symbol/state morphs;
   a single completion bounce plus haptic. Respect Reduce Motion, Increase
   Contrast and the user's animations setting. Stop repeating animation when
   hidden or idle.
6. Add long-press quick actions on session items with native menu feedback:
   Focus Terminal, Allow when waiting, Reject when waiting, and Copy task name.
7. Finish the Mac shell: state-aware template menu-bar symbol, native menu with
   sessions/statistics/settings, a SwiftUI settings panel, standard About panel,
   and a macOS-style asset-catalog app icon.
8. Measure CPU again in a fixture probe. The budget remains under 1% steady-
   state idle and under 3% while animating.

## Validation notes

- The real Touch Bar capture confirmed the pre-pass problems above: the esc
  tile and custom close tile were both visible; the session row was static;
  state/progress subviews were visibly manual; stats consumed the trailing edge
  as plain text.
- Apple's documentation explicitly warns that Touch Bar is an input device,
  not a display. Motion added in this pass must therefore remain sparse and
  user-action oriented; stats/time updates should be quiet and non-animated.

## Implementation note after hardware validation

A small runtime probe on the 2018 MacBook Pro confirmed that an
`NSPopoverTouchBarItem` can be registered in the third-party system tray and
its collapsed image appears correctly, but programmatic popover expansion does
not take over the bar in that tray context on macOS 15. The native popover
interaction is therefore implemented around the supported system-modal path:
tap pins open or toggles closed through the tray button's normal target/action.
A later hardware diagnostic showed that physical Control Strip delivery invokes
that action without calling `mouseDown` on the button at all, so press-and-hold
peek cannot be implemented reliably for a third-party tray item and is
intentionally absent rather than allowed to interfere with tapping. The
session picker itself is a real `NSScrubber`; private presentation remains
limited to expansion and is still isolated behind runtime symbol lookup.
