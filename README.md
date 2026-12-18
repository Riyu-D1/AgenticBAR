# AgenticBAR

AgenticBAR puts Devin sessions in your Mac menu bar. On a MacBook Pro with a
Touch Bar, the same sessions also appear as one button in the Control Strip.
Tap it and the sessions open across the bar. Close them, or let them time out,
and the normal Control Strip comes back.

![AgenticBAR app icon](docs/images/app-icon.png)

The brightness, volume, mute, and Siri controls stay where macOS put them.
AgenticBAR does not replace them.

AgenticBAR is not affiliated with, certified by, or endorsed by Cognition.
It does not use the Devin logo.

![The bar opening onto a session, then closing](docs/images/native-flow.gif)

The animation is the open, detail, and close motion. The still pictures of the strip button use the current mark.

## Requirements

- macOS 13 or later
- A Mac with an Intel or Apple silicon processor
- Terminal.app, for reading Devin sessions
- The Devin CLI, if you want sessions to appear. The app runs without it.

A Touch Bar is optional. These MacBook Pro models have one, when that Mac can
run macOS 13:

- 13-inch, 2017, 2018, 2019, 2020 Intel, and 2020 M1
- 15-inch, 2017, 2018, and 2019
- 16-inch, 2019

MacBook Air, Mac mini, iMac, and 14-inch or 16-inch MacBook Pros from 2021
onward do not have a Touch Bar. AgenticBAR still runs there. Sessions stay in
the menu bar, including approval actions.

2016 Touch Bar MacBook Pros top out at macOS 12, so they cannot run this app.

## Install the download

You do not need Xcode or a Swift toolchain.

1. Download `AgenticBAR-1.0.1-macOS.zip` from the latest successful
   [macOS workflow](https://github.com/Riyu-D1/AgenticBAR/actions/workflows/macos.yml)
   on `main`. Open the run, download the **AgenticBAR-macOS** artifact, and
   unzip it. GitHub wraps artifacts, so the file you want is the inner
   `AgenticBAR-1.0.1-macOS.zip`.
2. Unzip that inner archive. It contains `AgenticBAR.app` and `Install.txt`.
3. Drag `AgenticBAR.app` into your **Applications** folder. Do not launch it
   from Downloads or from the zip.
4. Open it from Applications and follow the Gatekeeper steps below.

GitHub asks you to be signed in to download a workflow artifact. This project
does not publish GitHub Releases.

The download is a universal app. The same zip runs on Intel and Apple silicon.
It is **unsigned** and **not notarized**. No Apple Developer certificate was
used. Gatekeeper will warn you. That warning is expected.

### Gatekeeper

- On macOS Sequoia and later, the first open is blocked. Go to **System
  Settings → Privacy & Security** and click **Open Anyway** beside the
  AgenticBAR message, then click **Open**.
- On earlier macOS versions, Control-click `AgenticBAR.app`, choose **Open**,
  then choose **Open** again.
- If macOS says the app is damaged or should be moved to the Trash, the
  quarantine flag is blocking the unsigned bundle. In Terminal:

  ```sh
  xattr -dr com.apple.quarantine /Applications/AgenticBAR.app
  ```

  Then open the app from Applications. That command does not sign the app. It
  only clears the download flag on this copy.

Do not turn Gatekeeper off.

The app has no Dock icon. After it opens, look in the menu bar for the node
mark.

![Menu bar mark on light and dark bars](docs/images/menubar-icon.png)

`Install.txt` inside the zip repeats these steps.

## Permissions

macOS may ask for two permissions. Neither is requested until it is needed,
except that opening a Devin session in Terminal can trigger Automation.

1. **Automation for Terminal.** AgenticBAR reads window titles and the visible
   text of the selected tab, and it can bring the matching Terminal window to
   the front. It does not write into Terminal through AppleScript.
2. **Accessibility.** Required only to type approval keys (Allow, Always,
   Reject). The menu item **Enable approval keys…** prompts for it, as does
   the first approval button. AgenticBAR does not ask at launch, and it does
   not need Input Monitoring.

If you miss a prompt, turn AgenticBAR on under **System Settings → Privacy &
Security → Accessibility** and **Automation**, then quit and reopen the app.

AgenticBAR does not send session text anywhere. Working time and the "done
today" count are stored only on this Mac, in `~/.agenticbar`, as opaque ids
and durations. Task names and Terminal contents are not saved.

## Usage

Click the menu-bar mark.

- **Waiting for a Devin session** means the Devin CLI is installed and nothing
  is running.
- **Devin CLI is not installed** means the `devin` command was not found on
  your PATH, in `~/.local/bin`, or in Homebrew's bin directory.
- **Devin is running, no session visible yet** means a `devin` process exists
  but Terminal is not showing a session AgenticBAR can name.
- Each session focuses that Terminal window. A session waiting for approval
  has a submenu: **Open Terminal**, **Allow**, **Always Allow**, and **Reject**.
- **Open on Touch Bar** opens the sessions on the Control Strip. It is
  disabled on Macs without a Touch Bar, and the menu says so.
- **Pause** hides the Touch Bar button until you resume. The menu bar stays.
- **Settings…** changes the open shortcut, how long the expanded bar stays up,
  animations, and launch at login.
- **Launch at Login** uses the system login item. Turn it off before you
  delete the app.

The default shortcut is **ctrl+opt+D**. It is registered only when this Mac
can show the Touch Bar. It does not require Accessibility or Input Monitoring.
In **System Settings → Keyboard → Touch Bar shows → Expanded Control Strip**,
macOS hides third-party strip buttons, so use the shortcut or the menu.

### On the Touch Bar

The strip button is dim when nothing is happening. It breathes slowly while
Devin is working, and a little faster, in orange, when a session needs
approval. Several sessions show a count. A completion flashes a checkmark once.
Reduce Motion, or turning animations off in Settings, holds the button still.

![Tray mark for idle, working, approval, and several sessions](docs/images/tray-mark.png)

That picture is the artwork for the strip button. The session bars below are rendered by the app from fixture names, not from a real account.

Tap the button to open the session list. Tap a session for its task, state,
working time, latest step, model, and context usage. **Open Terminal** raises
the right window. Allow, Always, and Reject appear only while that session is
waiting. Escape, the leading close control, or another tap on the strip button
closes the bar. It also closes itself after 8 seconds of no input, unless a
session is waiting for approval.

![One session](docs/images/expanded-list-one-session.png)

![Several sessions](docs/images/expanded-list-three-sessions.png)

![Session detail](docs/images/expanded-detail.png)

Empty, missing-Devin, and permission states use a short line of text instead
of a blank bar.

## Uninstall

1. Turn off **Launch at Login** in the menu if it is on.
2. Choose **Quit AgenticBAR**.
3. Move `AgenticBAR.app` from Applications to the Trash. If you installed
   from source, the app is in `~/Applications` instead.
4. Optionally delete `~/.agenticbar` to remove settings and local stats.
5. If Privacy & Security still lists the app, remove those entries.

From a source checkout, `make uninstall` quits the app and removes
`~/Applications/AgenticBAR.app`. It leaves `~/.agenticbar` in place.

## Build from source

You need macOS 13 or later and Xcode 15 or the Command Line Tools, including
both Intel and Apple silicon Swift toolchains so the download is universal.

```sh
make test
make dist
```

`make dist` writes `dist/AgenticBAR-1.0.1-macOS.zip`. That zip is unsigned, on
purpose, so another Mac does not treat a machine-local signature as a damaged
app. `make install` puts an ad-hoc signed copy in `~/Applications` for the Mac
you built on.

```sh
make install
open ~/Applications/AgenticBAR.app
```

Config is created at `~/.agenticbar/config.json`:

```json
{
  "animationsEnabled": true,
  "expandedAutoCloseSeconds": 8,
  "openTouchBarHotKey": "ctrl+opt+D",
  "pollIntervalSeconds": 1
}
```

`pollIntervalSeconds` is at least 1. `expandedAutoCloseSeconds` is from 3 to
60. An unreadable shortcut falls back to `ctrl+opt+D`.

Regenerate the fixture pictures with:

```sh
swift build
.build/debug/AgenticBAR --render-previews docs/images
```

That mode does not read Terminal or a real session. The app icon and menu-bar
template are drawn by `scripts/render_app_icon.py` (Python with Pillow).

See [docs/architecture.md](docs/architecture.md) for how the pieces fit, and
[docs/native-audit.md](docs/native-audit.md) for the Touch Bar layout notes.

## License

[MIT](LICENSE). Copyright 2026 AgenticBAR contributors.
