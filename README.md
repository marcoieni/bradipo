# bradipo

bradipo is a macOS menu-bar app that reminds you to take breaks. Breaks never interrupt your work — a screen glow and a small banner appear while your clicks and typing still reach your apps.

By default, you get a break every 20 minutes. There are two 2-minute breaks, then one 5-minute break, and the cycle repeats.

https://github.com/user-attachments/assets/0c9a9d9a-5a5a-4b4a-ba2b-9d2f74ea320c

## Features

<img src="Resources/Sloth.svg" alt="bradipo logo" width="240" align="right">

- **Menu bar.** Click the sloth to see the time until the next break, add or remove a minute, pause reminders, take a break now, or restart the timer. A countdown can take the sloth's place.
- **Breaks.** The banner shows a phrase from a list you can edit, such as **Look into the distance and blink slowly** for a short break or **Take an easy walk away from your desk** for a long one. Move the pointer onto it to stop or snooze the break, to make it a minute longer or shorter, or to start it over. Once you've dragged an edge or a corner to make the banner large enough, those buttons stay in view. Settings can preview a break, which doesn't count as one, to see how it looks or to drag the banner into place.
- **Warnings.** Turn on **Warn before a break** to have a small notice count down the last seconds before a break, at the top of every display. Your clicks go through it, and the break never waits for it.
- **Strict breaks.** If you tend to stop your breaks, turn on **Strict breaks**: once a break starts, you can't stop, snooze or shorten it. In an emergency, lock the screen, which ends it.
- **Meetings.** A break that comes due while another app uses the microphone or the camera waits until it stops, and can then wait a little longer, so it doesn't start the moment a call ends.
- **Apps.** A break can wait while an app you choose, such as a game, is in front. With **Hold breaks while chosen apps are open** on, it waits until you quit the app, even while you use another one. Turn on **Defer breaks in full screen** to have breaks wait while you watch a full-screen video and still get reminders when you browse in a window. In each case, you can set a grace period before the break starts.
- **Time away.** The countdown runs on while you read or watch a video. It stops while the screen is locked or the Mac is asleep, and goes on from there when you return. If you were away for at least the length of a short break, a fresh work interval starts instead, and if the long break was next and you were away for at least its length, the time away counts as it.
- **Working hours.** Reminders can keep to the days and hours you work.
- **History.** Settings shows, for each of the last 7 days, how many breaks ran their full length, how many you stopped or snoozed, and how many time away ended. bradipo keeps no more than those 7 days, only on your Mac, and you can turn the history off or clear it.
- **Automation.** bradipo can run a script or a shortcut when a break starts or ends, and other apps can control it with `bradipo://` links, for example from a Shortcuts automation, on macOS 26 or later, that pauses reminders while a Focus is on.

Change any of it in **Settings…** in the menu, where each row says what it does. bradipo comes in 52 languages, and uses your Mac's unless you choose another for it in **System Settings > General > Language & Region > Applications**.

<br clear="right">

## Screenshots

### Short break

<img src="docs/screenshots/break.png" alt="The break banner reads “Look into the distance and blink slowly” with 1:49 remaining. A glow runs along the bottom of the screen." width="580">

### Menu bar

<img src="docs/screenshots/menu-bar.png#gh-light-mode-only" alt="The sloth’s menu shows the time until the next break, with buttons to add or remove a minute, pause reminders, or restart the timer, and options to take a short or long break or open Settings." width="296">
<img src="docs/screenshots/menu-bar-dark.png#gh-dark-mode-only" alt="The sloth’s menu shows the time until the next break, with buttons to add or remove a minute, pause reminders, or restart the timer, and options to take a short or long break or open Settings." width="296">

### Settings

<img src="docs/screenshots/settings.png#gh-light-mode-only" alt="The Rhythm settings show a 20-minute work interval, 2-minute short breaks, and a 5-minute long break after two short breaks." width="832">
<img src="docs/screenshots/settings-dark.png#gh-dark-mode-only" alt="The Rhythm settings show a 20-minute work interval, 2-minute short breaks, and a 5-minute long break after two short breaks." width="832">

## Documentation

- [Scripts and shortcuts](docs/automation.md): what they're told, when and how they run, and why one might not.
- [Links](docs/links.md): the `bradipo://` links, for hotkeys in Raycast or Shortcuts, or to pause reminders during a Focus.
- [Development](docs/development.md): building, testing, and releasing.

## Install

bradipo runs on macOS 15 or later.

The same app works on Macs with Apple silicon and on Intel Macs.

Once it's installed, click the sloth and turn on **Launch at login** in **Settings > General** to have bradipo start whenever you log in.

### Install with Homebrew (recommended)

```sh
brew install --cask marcoieni/tap/bradipo
```

- **Update:** Run `brew upgrade --cask marcoieni/tap/bradipo`.
- **Uninstall:** Run `brew uninstall --cask bradipo`. Add `--zap` to delete your settings and break history too.

### Install without Homebrew

```sh
curl -fL https://github.com/marcoieni/bradipo/releases/latest/download/bradipo.tar.gz -o "$TMPDIR/bradipo.tar.gz" &&
  rm -rf "$TMPDIR/bradipo.app" &&
  tar -xzf "$TMPDIR/bradipo.tar.gz" -C "$TMPDIR" &&
  codesign --verify --strict "$TMPDIR/bradipo.app" &&
  test -x "$TMPDIR/bradipo.app/Contents/MacOS/bradipo" &&
  test -w /Applications &&
  rm -rf /Applications/bradipo.app &&
  mv "$TMPDIR/bradipo.app" /Applications
```

Without permission to change `/Applications`, the command stops without a message and leaves any installed bradipo as it was. Ask an administrator to run it.

To update, choose **Check for Updates…** in **Settings > General**, or quit bradipo and run the command again.

### Ask your agent

Paste this into a coding agent, such as Claude Code or Codex, on the Mac where you want bradipo:

```text
Install bradipo, a macOS menu-bar app, on this Mac.
1. Check that this Mac has macOS 15 or later. Stop if it doesn't.
2. Fetch https://raw.githubusercontent.com/marcoieni/bradipo/main/README.md with curl.
3. If Homebrew is installed, run the command under "Install with Homebrew (recommended)".
   Otherwise, run the command under "Install without Homebrew".
   Run only that one command, exactly as written.
4. Once it's installed, open bradipo.
```

### Install from the disk image

Download `bradipo-<version>.dmg` from the [latest release](https://github.com/marcoieni/bradipo/releases/latest), open it, and drag bradipo into Applications.

Since bradipo isn't notarized by Apple, macOS blocks it when you download this way.
To open it:

1. Click **Done** in the warning (not **Move to Trash**).
2. Open **System Settings > Privacy & Security**.
3. Click **Open Anyway** next to the bradipo message and confirm.
