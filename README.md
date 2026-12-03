# bradipo

<img src="Resources/Sloth.svg" alt="bradipo logo" width="240" align="right">

bradipo is a menu-bar app for macOS that reminds you to take breaks from work. A break doesn't block your Mac: a glow around the screen and a small banner show it, and clicks and keystrokes keep reaching your apps.

By default, a break comes every 20 minutes. Two breaks of 2 minutes are followed by one of 5 minutes, and the cycle repeats. The short breaks are for a walk or a change of posture, and the long one for time away from the screen: see this [2026 research review](https://doi.org/10.1111/obr.70152) and the [UK Health and Safety Executive guidance on screen breaks](https://www.hse.gov.uk/msd/dse/work-routine.htm).

- **Menu bar.** Click the sloth to see the time until the next break, pause reminders, take a break now, or restart the timer. A countdown can take the sloth's place.
- **Breaks.** The banner shows a phrase from a list you can edit, such as **Look into the distance and blink slowly** for a short break or **Take an easy walk away from your desk** for a long one. Move the pointer onto it to stop or snooze the break.
- **Meetings.** A break that comes due while another app uses the microphone or the camera waits until it stops.
- **Apps.** A break can also wait while an app you choose, such as a game, is in front.
- **Time away.** The countdown runs on while you read or watch a video. Locking the screen or putting the Mac to sleep starts a fresh work interval when you return, and if the long break was next and you were away for at least its length, the time away counts as it.
- **Working hours.** Reminders can keep to the days and hours you work.
- **Automation.** bradipo can run a script or a shortcut when a break starts or ends, and other apps can control it with `bradipo://` links.

Change any of it in **Settings…** in the menu, where each row says what it does. bradipo comes in 50 languages, and uses your Mac's unless you choose another for it in **System Settings > General > Language & Region > Applications**.

<br clear="right">

## Documentation

- [Scripts and shortcuts](docs/automation.md): what they're told, when and how they run, and why one might not.
- [Links](docs/links.md): the `bradipo://` links, for hotkeys in Raycast or Shortcuts.
- [Development](docs/development.md): building, testing, and releasing.

## Install

bradipo runs on macOS 26 or later. Release builds are for Apple silicon. To install the latest release, run this in Terminal:

```sh
curl -fL https://github.com/marcoieni/bradipo/releases/latest/download/bradipo.tar.gz -o "$TMPDIR/bradipo.tar.gz" &&
  rm -rf "$TMPDIR/bradipo.app" &&
  tar -xzf "$TMPDIR/bradipo.tar.gz" -C "$TMPDIR" &&
  codesign --verify --strict "$TMPDIR/bradipo.app" &&
  test -x "$TMPDIR/bradipo.app/Contents/MacOS/bradipo" &&
  rm -rf /Applications/bradipo.app &&
  mv "$TMPDIR/bradipo.app" /Applications
```

Then open bradipo from Applications. To update, choose **Check for Updates…** in the General section of Settings, or quit bradipo and run the command again. If the download is incomplete or the app in it is damaged, the command leaves your installed copy in place.

Releases aren't notarized by Apple, so macOS blocks copies downloaded with a browser until you allow them. Files downloaded with `curl` or **Check for Updates…** aren't quarantined, so macOS skips that check. Install and update this way only if you trust this repository.

### Install with Homebrew

If bradipo is already in Applications and you installed it without Homebrew, quit it and move it to the Trash first. You keep your settings, though you might need to turn **Launch at login** back on. Then run:

```sh
brew install --cask marcoieni/tap/bradipo
```

The cask removes the quarantine that Homebrew adds, so install it only if you trust this repository and [the tap](https://github.com/marcoieni/homebrew-tap).

To update, run `brew upgrade --cask marcoieni/tap/bradipo`. With the short name, Homebrew can take a day to notice a new release. To uninstall, run `brew uninstall --cask bradipo`, or add `--zap` to delete your settings too.

### Install from the disk image

Download `bradipo-<version>.dmg` from the [latest release](https://github.com/marcoieni/bradipo/releases/latest), open it, and drag bradipo into Applications.

macOS blocks bradipo the first time you open each version you download this way. In the warning, click **Done**, not **Move to Trash**. Then open **System Settings > Privacy & Security**, click **Open Anyway** next to the message about bradipo, and confirm. Versions installed with **Check for Updates…** don't need this step.

If macOS reports that bradipo is damaged instead, and you downloaded it from this repository's [Releases](https://github.com/marcoieni/bradipo/releases) page, remove the download quarantine in Terminal:

```sh
xattr -dr com.apple.quarantine /Applications/bradipo.app
```

If your copy came from anywhere else, move it to the Trash and download it again from the Releases page.
