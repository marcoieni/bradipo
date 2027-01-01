# Scripts and shortcuts

bradipo can run a script of yours, a shortcut from the Shortcuts app, or both, when a break starts and when it ends. For example, they can pause your music, turn on a Focus with the **Set Focus** action, or keep a log of your breaks. Choose them in the Automation section of Settings. Until you choose one, nothing runs.

To control bradipo from a script or a shortcut instead, see [Links](links.md).

## When they run

Unlike the sounds, scripts and shortcuts run for every break, so the one for the end can undo what the one for the start did.

| Runs | When |
| --- | --- |
| The start script and shortcut | A break comes due, you start one from the menu or with a [link](links.md), or one comes back after a snooze. |
| The end script and shortcut | A break has run its full length, you stop or snooze it, reminders are paused during it, which snoozes it first, or time away ends it. |
| Neither | **Restart Timer** starts the same break over, the minus or plus button or a [link](links.md) makes it shorter or longer, you quit bradipo during a break, or an update relaunches it during one. |

The notice that **Warn before a break** shows runs nothing. The start script and shortcut wait for the break itself.

Time away ends a break when you leave, not when you come back: as the screen locks, the screen saver starts, the Mac or its display goes to sleep, or you switch user sessions. So if your display goes to sleep two minutes into a five-minute break, a script that resumes your music plays it to an empty room. A script that starts as the Mac goes to sleep might only finish once it wakes.

bradipo doesn't wait for a script or a shortcut and never stops one. A slow one doesn't hold up a break, and one that's still running when the next break starts or ends runs alongside the new one, even if it's the same shortcut. What a script prints and what a shortcut outputs are discarded.

## Scripts

bradipo tells the script what happened in two environment variables, so you can choose the same file in both rows:

| Variable | Value |
| --- | --- |
| `BRADIPO_EVENT` | `break-start` or `break-end` |
| `BRADIPO_BREAK` | `short` or `long`, the kind of break that started or ended |

For example, this script keeps a log of your breaks:

```sh
#!/bin/sh
echo "$(date '+%F %T') $BRADIPO_EVENT $BRADIPO_BREAK" >> "$HOME/bradipo-breaks.log"
```

### How a script runs

- bradipo runs the file itself, not through a shell. So the file must be executable, which `chmod +x` followed by its path makes it in Terminal, and a script must start with a line that names its interpreter, such as `#!/bin/sh` or `#!/usr/bin/osascript`.
- The script gets no arguments.
- Apart from the two variables, its environment and its working directory are bradipo's own, not your shell's. When bradipo is opened from Finder or at login, files such as `.zshrc` aren't read, the working directory is `/`, and `PATH` is `/usr/bin:/bin:/usr/sbin:/sbin` unless you've set another with `launchctl`. So call a command that's installed elsewhere by its full path, such as `/opt/homebrew/bin/…`, or set `PATH` in the script, and name files by their full paths too.
- If `open` in Terminal is what launches bradipo, bradipo gets that shell's environment instead, so a script that works then can still fail after you next log in. If bradipo is already running, `open` doesn't launch it again, and its environment stays as it was.

### When a script doesn't run

If the file is missing or isn't executable, its row in Settings says so. A script that can't run for another reason, such as a first line that names a missing interpreter, shows nowhere in Settings. Neither does one that runs but fails, by exiting with a status other than 0 or being stopped by a signal. bradipo doesn't beep or show an alert for either, as a break can start while you're away from the screen.

bradipo notes the reason in the system log, under the subsystem `com.marcoieni.bradipo` and the category `scripts`. macOS only shows that log to an administrator. From an administrator's account, this command in Terminal shows what bradipo noted in the last hour:

```sh
log show --last 1h --predicate 'subsystem == "com.marcoieni.bradipo" && category == "scripts"'
```

Each line gives the reason, but not the file's path, which shows as `<private>`. For a first line that names a missing interpreter, the reason ends with `No such file or directory`, though it's the interpreter that's missing, not the script. For a script that fails as it runs, the line says `failed` and gives its exit status, as in `The script exited with status 7.`, or the signal that stopped it. What the script prints is discarded, so to find out more, have it write to a file of its own.

## Shortcuts

The pop-up menu in each row lists your shortcuts by name. It catches up when you come back to the Settings window, so a shortcut you've just made in the Shortcuts app is there. bradipo saves which shortcut you chose rather than its name, so it goes on running a shortcut that you rename.

bradipo runs the shortcut in the background, as the `shortcuts run` command in Terminal does, without opening the Shortcuts app. It gives the shortcut a dictionary as its input, with the event and the kind of break in the same words that a script is told them:

| Key | Value |
| --- | --- |
| `event` | `break-start` or `break-end` |
| `break` | `short` or `long`, the kind of break that started or ended |

So a short break that starts gives the shortcut `{"event":"break-start","break":"short"}`. A shortcut that doesn't use its input ignores it. To have one shortcut serve both rows, or tell short breaks from long ones, start it with the **Get Dictionary from Input** action, follow it with **Get Dictionary Value** for the key `event` or `break`, and check the value with **If**.

### When a shortcut doesn't run

If you delete the shortcut, its row in Settings says **The shortcut is missing.** bradipo doesn't beep or show an alert for a shortcut that's missing or that fails as it runs. It notes what went wrong in the system log, under the category `shortcuts`:

```sh
log show --last 1h --predicate 'subsystem == "com.marcoieni.bradipo" && category == "shortcuts"'
```

- A line about a shortcut that failed names it as `<private>` and gives what Shortcuts said went wrong, such as `Error: The operation couldn’t be completed. Couldn’t find shortcut` for one that's been deleted. What Shortcuts said is noted as it is, so it can include details from the shortcut, such as its name.
- If the pop-up menu lists none of your shortcuts though you have some, a line that starts with `Couldn't list the shortcuts` says why.
- A shortcut with an action that runs a script, such as **Run Shell Script**, fails until you turn on **Allow Running Scripts** in the Advanced settings of the Shortcuts app. The log then says that your Shortcuts security settings don't allow you to run scripting actions.

## Permissions

To macOS, what a script does is bradipo's doing: a script runs with the permissions that macOS has given bradipo. The first time a script controls another app, for example with `osascript`, macOS asks whether bradipo may control that app. A shortcut has its own permissions, which you give it in the Shortcuts app.

bradipo runs whatever file and shortcut its settings name. So an app that can change bradipo's settings can choose which script and which shortcut bradipo runs. A [link](links.md) can't change them.
