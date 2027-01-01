# Links

Other apps can run the actions in bradipo's menu by opening a `bradipo://` link. That way you can give them keyboard shortcuts in Raycast or Shortcuts, or run them from a script. If bradipo isn't running, the link opens it first.

With the menu open, press **⌘P** to pause or resume reminders, **⌘R** to restart the timer, and **⌘-** or **⌘+** to take a minute from the countdown or add one. Click the down chevron beside the pause or play button to choose or change when a pause ends. During a break, a snooze button takes the pause button's place, so **⌘P** snoozes the break, and the chevron lists the other lengths to snooze it for. With the keyboard, highlight the countdown row and open its submenu with the Right Arrow (Left Arrow in a right-to-left interface). During a break with no other length to snooze it for, such as outside working hours, the chevron is hidden and the row has no submenu.

| Link | Menu action |
| --- | --- |
| `bradipo://pause` | The pause button. During a break, the snooze button and then the pause button. |
| `bradipo://pause?minutes=30` | **For 30 Minutes**, for 1 to 10080 minutes |
| `bradipo://pause?until=17:30` | **Until…** |
| `bradipo://resume` | The play button |
| `bradipo://toggle-pause` | The pause or play button, or during a break the snooze button and then the pause button. The link can also set a pause end with `minutes` or `until`. |
| `bradipo://take-break` | **Take a Short Break** or **Take a Long Break**, whichever is next |
| `bradipo://take-long-break` | **Take a Long Break Early**, or **Take a Long Break** when the long break is next |
| `bradipo://stop-break` | **Stop Short Break** or **Stop Long Break** |
| `bradipo://snooze-break` | The snooze button, which takes the pause button's place during a break |
| `bradipo://restart-timer` | The restart button |
| `bradipo://remove-time` | The minus button |
| `bradipo://remove-time?minutes=5` | The minus button, for 1 to 99 minutes at once |
| `bradipo://add-time` | The plus button |
| `bradipo://add-time?minutes=5` | The plus button, for 1 to 99 minutes at once |
| `bradipo://settings` | **Settings…** |

An action that the menu doesn't offer at the moment does nothing, such as taking a break while reminders are paused, or snoozing between breaks.

During a strict break, `stop-break`, `snooze-break`, `pause` and `toggle-pause` do nothing, and `remove-time` can only take back time that was added to the break. `add-time` and `restart-timer` still work. A break is strict if **Strict breaks** was on in Settings when it started, so turning the setting on or off applies from the next break.

During a break, `pause` and `toggle-pause` snooze the current break, then pause reminders. The end script and shortcut run, and **History** counts the break as snoozed.

A hotkey leaves VoiceOver no menu item to read, so with VoiceOver on, a link that starts, stops or snoozes a break has it say so, such as **Short break over**. A link that pauses reminders during a break says that it snoozed the break, such as **Short break snoozed**. A link that restarts the timer, or adds or removes time, has it read the new time while the countdown runs, such as **19 minutes, 59 seconds remaining**.

`remove-time` and `add-time` move the countdown by all the minutes they ask for, or not at all. As with the buttons, `remove-time` needs more time left than it takes, so it never starts or ends a break, and `add-time` doesn't take the countdown, or a break's length, past 99:59. For example, `remove-time?minutes=5` with 3:00 to go does nothing, and so does `add-time?minutes=10` at 95:00.

## How long a pause lasts

- `minutes` is a whole number from 1 to 10080, which is a week. As in the menu, the pause is rounded up to the whole minute.
- `until` is a time such as `9:00` or `17:30`, for the next time the clock shows it: later today, or tomorrow if it has already gone by.
- `until` can also be a date and time, such as `2026-12-01T09:00`, or one with its offset from UTC, such as `2026-12-01T09:00+01:00` or `2026-12-01T08:00Z`. The moment must be in the future.
- Seconds are optional, and a date and time can have a fraction of a second, as in `2026-12-01T08:00:00.000Z` from JavaScript's `toISOString()`. When the pause ends part way through a minute, as with `until=9:30:59`, the menu and the countdown's tooltip name the second too, for example **Reminders paused until 9:30:59**.

A link that bradipo can't read beeps and does nothing. bradipo notes why in the system log, which macOS only shows to an administrator:

```sh
log show --last 1h --predicate 'subsystem == "com.marcoieni.bradipo" && category == "links"'
```

## Open a link

To try a link in Terminal, run:

```sh
open -g "bradipo://pause?minutes=30"
```

`-g` opens the link in the background, so the app you're using keeps the keyboard. Without it, bradipo comes to the front and tries to give the keyboard back to that app, unless its Settings window is open. `bradipo://settings` opens Settings in front of your other windows, and without `-g` it also takes the keyboard. The quotes stop the shell from reading `?` as a wildcard.

### Raycast

Create a Quicklink with a bradipo link, or a Script Command that opens one, such as:

```sh
#!/bin/sh
# @raycast.schemaVersion 1
# @raycast.title Pause bradipo for 30 Minutes
# @raycast.mode silent
open -g "bradipo://pause?minutes=30"
```

Save the script as a file such as `pause-bradipo.sh` in a folder you've added to Raycast's Script Commands, and make it executable with `chmod +x pause-bradipo.sh`, or Raycast won't list it. Then give the Quicklink or the Script Command a hotkey in Raycast's settings.

### Shortcuts

Make a shortcut with the **Open URLs** action and a bradipo link. In the shortcut's details, click **Add Keyboard Shortcut** and press the keys you want.

For the other way around, to have bradipo run a shortcut when a break starts or ends, see [Scripts and shortcuts](automation.md#shortcuts).

### Pause reminders during a Focus

bradipo can't tell when a Focus is on, but on macOS 26 or later, an automation in the Shortcuts app can pause reminders while one is. Make an automation for when the Focus you choose turns on, with the **Open URLs** action and `bradipo://pause`. Make a second one for when that Focus turns off, with `bradipo://resume`. Set both to run without asking you first, with **Run Immediately** or by turning off **Confirm Before Run**.

- If the Focus turns on during a break, the link snoozes the current break, then pauses reminders. So if your [start shortcut](automation.md#when-they-run) turns on that Focus, each break is snoozed as soon as it starts. Have the shortcut turn on a different Focus instead.
- If the Focus turns on during a strict break, the link does nothing, so reminders aren't paused. Pause them in the menu once the break is over.
- A pause with no end isn't kept when bradipo relaunches, such as after an update or a restart of the Mac, so reminders come back even if the Focus is still on. Pause them in the menu then.
- bradipo has only one pause. So turning the Focus on drops the end you chose for a pause, and turning it off resumes reminders even if you paused them yourself.
- When reminders resume, the countdown goes on from where it stopped, unless time away or the end of working hours started it over.

## What links can't do

Links can only run the actions above. They can't change settings or quit bradipo, and they don't send anything back. So a link can't choose or change the [scripts and shortcuts](automation.md) that run when a break starts or ends.

A link that starts, stops or snoozes a break, or pauses reminders during one, does run the script and the shortcut you've chosen for that, as the menu does. Web pages can open links too, and so make your own script or shortcut run, but browsers usually ask you first, unless you've let the site open such links without asking.
