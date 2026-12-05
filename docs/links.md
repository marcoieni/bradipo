# Links

Other apps can run the actions in bradipo's menu by opening a `bradipo://` link. That way you can give them keyboard shortcuts in Raycast or Shortcuts, or run them from a script. If bradipo isn't running, the link opens it first.

With the menu open, press **⌘P** to pause or resume reminders, **⌘R** to restart the timer, and **⌘-** or **⌘+** to take a minute from the countdown or add one. In the minute before a break, press **⌘S** to snooze it, if the snooze length is longer than a minute. Click the down chevron beside the pause or play button to choose or change when a pause ends. With the keyboard, highlight the countdown row and open those pause durations with the Right Arrow (Left Arrow in a right-to-left interface).

| Link | Menu action |
| --- | --- |
| `bradipo://pause` | The pause button |
| `bradipo://pause?minutes=30` | **For 30 Minutes**, for 1 to 10080 minutes |
| `bradipo://pause?until=17:30` | **Until…** |
| `bradipo://resume` | The play button |
| `bradipo://toggle-pause` | The pause or play button. The link can also set a pause end with `minutes` or `until`. |
| `bradipo://take-break` | **Take a Short Break** or **Take a Long Break**, whichever is next |
| `bradipo://take-long-break` | **Take a Long Break** |
| `bradipo://stop-break` | **Stop Short Break** or **Stop Long Break** |
| `bradipo://snooze-break` | **Snooze Short Break** or **Snooze Long Break** during a break, or the snooze button beside the countdown in the minute before one. Before a break, the snooze length must be longer than a minute, so that the break comes later than it would have. |
| `bradipo://restart-timer` | The restart button |
| `bradipo://settings` | **Settings…** |

An action that the menu doesn't offer at the moment does nothing, such as pausing during a break, taking a break while reminders are paused, or snoozing a break that's more than a minute away.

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

## What links can't do

Links can only run the actions above. They can't change settings or quit bradipo, and they don't send anything back. So a link can't choose or change the [scripts and shortcuts](automation.md) that run when a break starts or ends.

A link that starts, stops or snoozes a break does run the script and the shortcut you've chosen for that, as the menu does. Snoozing a break before it starts runs neither, as no break starts or ends. Web pages can open links too, and so make your own script or shortcut run, but browsers usually ask you first, unless you've let the site open such links without asking.
