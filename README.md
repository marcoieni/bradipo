# bradipo

<img src="Resources/Sloth.svg" alt="bradipo logo" width="240" align="right">

Bradipo is a macOS app that reminds you to take breaks from work.
The break doesn't interrupt you: clicks and keystrokes continue reaching your apps.

bradipo is a menu-bar break reminder for macOS. Click the sloth in the menu bar to see the time until your next break, or [show a countdown in its place](#settings). By default, a break is every 20 minutes. The first two breaks last 2 minutes each and the third lasts 5 minutes. The cycle then repeats. You can keep typing or clicking elsewhere on the screen. Drag the center of the sloth card to move it. Drag an edge to change its width or height, or a corner to change both. Bradipo remembers its size and position on each display for future breaks. As the break runs, a lighter shade drains from the card, so you can see how much of the break is left. Move the pointer onto the card for two buttons: **Stop** ends the break early and starts a fresh work interval, and **Snooze 2 min** puts it off for the snooze length instead. A click anywhere else on the card does nothing, so a stray click doesn't end a break. With Increase Contrast enabled, the buttons have solid outlines, and the button or arrow under the pointer shows dark on light.

The short breaks give you time for an easy walk or a change of posture. In lab studies, short walking breaks during long periods of sitting reduced the rise in blood glucose after meals. The longer break gives you time away from the screen after an hour of accumulated work. You can adjust all three lengths and the number of short breaks in [Settings](#settings). [2026 research review](https://doi.org/10.1111/obr.70152) · [UK Health and Safety Executive guidance on screen breaks](https://www.hse.gov.uk/msd/dse/work-routine.htm)

If you choose **Always** for **Show the countdown in the menu bar** in [Settings](#settings), the sloth peeks up from the menu bar for 1.5 seconds at launch before your first work interval starts. With Reduce Motion enabled or when a [link](#control-bradipo-from-other-apps) opens bradipo, the countdown appears immediately.

Click the menu bar icon or countdown to pause reminders, start the next short or long break early, or restart the timer. While reminders are paused, the icon or countdown dims behind a pause symbol. The break action shows how many short breaks remain before the next long break. During the last short break it says **Long break next**. Once the long break is next, **Take a Long Break** says **Starts a new cycle**. While a short break is next, **Take a Long Break** starts a long break now and begins a new cycle. Between breaks, while [a call](#meetings-and-time-away) or an app that holds breaks keeps you from taking one and reminders aren't paused, the break action and **Take a Long Break** are greyed out and say what holds them instead, for example **Discord is using the mic**, **Camera in use** or **Factorio is in front**. The open menu keeps them up to date as a call starts or ends, outside working hours too. While reminders are paused, the pause greys them out, and they don't name a call or an app. During a break, **Restart Timer** resets the break to its full length. **Stop Short Break** or **Stop Long Break** ends it early and starts a fresh work interval. The banner shows a phrase from a list of ideas for that kind of break, which you can change in [Settings](#settings). If you delete them all, it says which kind of break is running. Once the pointer moves onto the banner, its buttons take the place of what it says. A banner that comes up under the pointer keeps its words until the pointer moves. A click on it then brings up the buttons too, without pressing one. VoiceOver announces each break that starts on its own, with the banner's phrase if it shows one. Every break that runs its full length, even one you start yourself, is announced as it ends, for example **Short break over**. Nothing is announced when you stop or snooze a break yourself, or when time away ends one. Ending a break early still counts it toward the cycle, unless you snooze it. Time away keeps your place in the cycle, unless it [counts as the long break](#meetings-and-time-away). Relaunching bradipo starts a new cycle with your saved settings.

To put a break off instead of ending it, snooze it. During a break, the menu offers **Snooze Short Break** or **Snooze Long Break**, which says when the next break comes, for example **Back in 2 min**. On the banner, the button names the snooze length, as in **Snooze 2 min**. The arrow beside it opens a menu to snooze this break for another length. It lists 20 seconds, 1, 2, 5 and 10 minutes, without those longer than the work interval, and the button's own length, which is checked. If that leaves only the button's own length, there's no arrow. The menu lists the same lengths, with the same check, under **Snooze Short Break For** or **Snooze Long Break For**, below its snooze action, so you can choose one with the keyboard too. It's there only when there's another length to choose. The next snooze uses the length you set again. Snoozing ends the break without counting it, and once the snooze length has gone by, the same kind of break starts at its full length, unless a change to **Short breaks before a long break** or **Long breaks** during the break or the snooze makes the other kind due. It's a new break, so the banner can show another of your phrases. A long break you snooze stays next, even one you took with **Take a Long Break** while a short break was next. You can snooze as often as you like. Meanwhile, the countdown runs down to that break, and its tooltip says **Short break snoozed** or **Long break snoozed**. The break starts as one that comes due does: a meeting or an app that holds breaks can hold it, VoiceOver announces it, and the start sound plays if it's on. Pausing reminders holds the snooze. The break action, **Take a Short Break** or **Take a Long Break**, starts that break at once. Time away, the end of working hours, **Restart Timer**, or a change to the work interval ends the snooze and starts a fresh work interval, with the snoozed kind of break still next. A snoozed long break is next like any other, so time away that lasts at least its length [counts as the long break](#meetings-and-time-away), and a short break comes next. During a break outside working hours, such as one you start yourself or one that's still running when they end, the menu says **Waits for working hours** instead, without the list of lengths, the banner's button says just **Snooze**, without the arrow, and the next break comes a full work interval after they begin. A snooze lasts no longer than the work interval. VoiceOver reads the banner as one button, which ends the break. It has an action for each length in the arrow's menu, such as **Snooze for 2 minutes**, or **Snooze until working hours** outside them.

Under **Pause Reminders**, choose how long the pause lasts: **For 30 Minutes**, **For 1 Hour**, **For 2 Hours**, **For 4 Hours**, **Until…** to set a date and time, or **Indefinitely**. Choosing **Until…** puts the keyboard in the date and time picker. While that window, or another bradipo alert or file chooser, waits for an answer, clicking the countdown brings that window to the front instead of opening the menu, but the banner still works. If another app still has the keyboard, click the window to type in it. A timed pause ends by the clock, even if the Mac sleeps through part of it. A length is rounded up to the whole minute, so **For 1 Hour** at 14:00:45 pauses until 15:01. While it lasts, the menu and the countdown's tooltip say when reminders resume, for example **Reminders paused until 15:30** or **Reminders paused until tomorrow at 9:00**. To end a pause early, choose **Resume Reminders**. To change when it ends, choose again under **Pause Reminders**. When a pause ends, the countdown goes on from where it stopped, unless time away, the end of working hours, a change to the work interval, or a relaunch reset it meanwhile. **Restart Timer** also ends a pause. A timed pause continues after you relaunch bradipo or restart the Mac, while reminders paused indefinitely resume.

bradipo supports Arabic, Bengali, Bulgarian, Catalan, Chinese (Simplified and Traditional), Croatian, Czech, Danish, Dutch, English, Estonian, Filipino, Finnish, French, German, Greek, Gujarati, Hebrew, Hindi, Hungarian, Indonesian, Italian, Japanese, Kannada, Korean, Latvian, Lithuanian, Malay, Malayalam, Marathi, Norwegian Bokmål, Persian, Polish, Portuguese (Brazil and Portugal), Romanian, Russian, Slovak, Slovenian, Spanish, Swahili, Swedish, Tamil, Telugu, Thai, Turkish, Ukrainian, Urdu, and Vietnamese. To choose a language for bradipo, go to **System Settings > General > Language & Region > Applications** and reopen the app. Otherwise, bradipo uses the first supported language in your **Preferred Languages**, falling back to English. That language also names the days and months in the menu and the countdown's tooltip, the days in Settings, and the time left that VoiceOver reads. Times, dates and weeks still follow your Mac's settings, including the 12- or 24-hour clock, your region's order of day and month where that language has one, and the first day of the week.

<br clear="right">

### Settings

Choose **Settings…** in the menu to open the settings window, and pick a section in its sidebar. To find a setting by name, type in the search field above the sections: the sidebar lists the sections and settings that match, with the matching letters highlighted. Choose one with the pointer or the arrow keys to open its section with that setting marked for a moment. Clear the field or press Esc to get the sections back. Changes are saved as you make them and remembered after relaunch. Most apply at once. Changing the work interval restarts the current one, and a break that's already running keeps its length.

- **Rhythm.** Under **Work interval**, **Short break length**, **Long break length**, or **Snooze length**, choose a preset, or choose **Custom** to type minutes and seconds in the row, up to 99:59. The fields accept decimal digits in your script, such as ۷ and ۳۰ for 7 minutes and 30 seconds. They're saved when you press Return or leave the fields, for example by clicking elsewhere in the window, and the pop-up then shows the length, such as **7 min 30 sec**. Press Esc to cancel. If what you type isn't a length, such as 0:00, Return keeps the fields open, and the row says **Enter a length from 0:01 to 99:59.** VoiceOver announces it too. Leaving the fields with such text keeps the saved length, as Esc does. **Short breaks before a long break** sets how many short breaks come before each long one. Turn off **Long breaks** to take only short breaks; a long break already running still finishes. While it's off, the other long-break settings are greyed out, **Take a Long Break** is hidden in the menu, and the break action doesn't show the remaining count. Turning it on again starts a new cycle. **Snooze length** sets how long a break you snooze stays away. It's 2 minutes by default, and a new length applies from the next snooze.
- **Working Hours.** Turn on **Remind only during working hours** to have breaks come due only at the times you choose. It's off by default, and while it's off, the hours below it are greyed out. Under **Days and hours**, each day of the week has a row, in the order your region's weeks start, with the day's blocks of working hours, such as 8:00 to 13:00 and 14:30 to 18:00. By default, Monday to Friday each have one block from 9:00 to 17:00, and Saturday and Sunday say **Day off**. To add a block, click **+** beside the day's last block. The new block starts an hour after that one ends and lasts an hour, so 14:00 to 15:00 follows 9:00 to 13:00. It's on the same day even past midnight, so after 22:00 to 6:00 on Friday, **+** adds 7:00 to 8:00 on Friday morning. On a day off, **+** adds 9:00 to 17:00. Click **−** beside a block to remove it. At least one block stays in the week. A block that ends at or before its start runs into the next day, so 22:00 to 6:00 on Friday covers Friday night, and the same start and end cover 24 hours. Below such blocks, the row says **Ends the next day.** or **Lasts 24 hours.** Blocks that overlap or touch, such as 9:00 to 13:00 and 13:00 to 17:00, count as one, so the work interval runs on from one into the other. Outside working hours, the countdown holds at the full work interval and dims behind a moon. The menu says when reminders are back, for example **Outside working hours · Back Monday at 9:00**, or **Outside working hours · Back at 14:30** during a lunch break. A fresh work interval starts when the hours begin. A break that's running when they end still finishes, and you can still start one from the menu. Reminders you pause stay paused when working hours start or end, and the countdown shows the pause symbol. A timed pause that ends outside working hours leaves the countdown waiting behind the moon.
- **Break Screen.** Turn off **Show the break banner** to use just the border glow during breaks. **Reset on All Displays** restores the banner's original size and bottom-center position on every display. **Short break phrases** and **Long break phrases** list what the banner can say during each kind of break, one phrase per line. They start with a few ideas, such as **Look into the distance and blink slowly** for short breaks and **Take an easy walk away from your desk** for long ones. Edit or delete them, or type your own, such as **Have a walk**. Until you edit a list, its ideas are in bradipo's language, and change with it. Once you do, it keeps what you typed. For each kind of break, the banner picks a phrase at random and skips the last one it showed if the list has another. Only breaks that show a banner count toward that rotation. Relaunching bradipo clears its memory of the last phrase. Delete every phrase in a list to have the banner say just **Short break** or **Long break**, as the empty list shows in grey. A running break keeps the phrase it picked at the start, even if you edit the list or turn the banner off and back on. The banner is as wide as its phrase needs, up to a limit, and at least as wide as its buttons. A phrase past the limit goes on to a second line, and ends in an ellipsis if two lines aren't enough. A line takes about 60 letters of English, and fewer of wider characters, such as Chinese ones or emoji. A banner you've moved keeps its place on the display, and one you've resized keeps its scale: dragged to twice its size, it shows every phrase at twice the size that phrase needs. While **Show the break banner** is off, both lists are greyed out, and so is **Long break phrases** while **Long breaks** is off. Click the **Accent color** well to change the glow and banner, or **Restore Mist Blue** to return to the default. Drag the **Border glow intensity** slider to preview the glow on every display until you let go. At 0% the border disappears. Above 50% it spreads farther into the screen. By default, the glow and the banner are left out of screen sharing, recordings, and screenshots, though some capture apps might still show them. Turn on **Show breaks in screen sharing** to include them. Either way, the menu bar icon or countdown stays visible, and so does the menu of snooze lengths that the banner's arrow opens.
- **Sounds.** Turn on **Play a sound when a break starts** to hear a sound when a break begins, or **Play a sound when a break ends** to hear one when it has run its full length. Both are off by default. Neither plays when you start, stop, or snooze a break yourself, or when time away ends one. A break that comes after a snooze plays the start sound. To change a sound, choose another in the pop-up menu beside its switch, which lists the macOS alert sounds by the names that System Settings gives them in bradipo's language. bradipo plays it as you choose it. Until you choose others, a break starts with Pluck and ends with Crystal. While a switch is off, its menu is greyed out.
- **Automation.** See [Run a script when a break starts or ends](#run-a-script-when-a-break-starts-or-ends) and [Run a shortcut when a break starts or ends](#run-a-shortcut-when-a-break-starts-or-ends).
- **Meetings.** See [Meetings and time away](#meetings-and-time-away).
- **Apps.** A break can wait while an app that it shouldn't interrupt is in front, such as a game. **Apps that hold breaks** lists the apps that are open and have an icon in the Dock, when you open the section or come back to the Settings window. Turn one on to have it hold breaks. The switches stay in place as you choose apps. When you return to Settings, the apps you chose are listed first. To add an app that isn't open, click **Add App…** beside the title and choose the app. It's listed, turned on. The countdown keeps running while the app is in front. If a break comes due then, the timer holds at zero, and the menu and the countdown's tooltip name the app, for example **Short break due · Factorio is in front**. The full break starts as soon as no app that holds breaks is in front, when you switch to another app or quit that one. If a call is on by then, the break waits for it instead: see [Meetings and time away](#meetings-and-time-away). If you switch to the app during a break, the reminder stays visible and the break finishes on schedule. While the app is in front, **Take a Short Break** and **Take a Long Break** are greyed out in the menu and, unless reminders are paused, name it, for example **Factorio is in front**, so switch to an app that doesn't hold breaks to take a break yourself. Apps that hold breaks stay listed, turned on, even when they aren't open. Turn one off to stop it holding breaks. The app in front is the last one you switched to that has an icon in the Dock. A menu-bar app or a launcher that opens over it, such as Raycast, doesn't take its place, even if you've added that app to the list, and neither do bradipo's menu and Settings window, so the break stays held meanwhile.
- **General.** Turn on **Launch at login** to have macOS open bradipo when you sign in. **Show the countdown in the menu bar** starts out as **Never**. The sloth icon takes less room and lets bradipo skip the once-a-second countdown updates between breaks when the menu is closed and VoiceOver is off. Choose **Always** to show the countdown throughout the work interval and the break. Choose **Near and during breaks** to see the sloth most of the time, and the countdown from a minute before each break until the break ends. That includes a break that's due but [waits for a meeting](#meetings-and-time-away) or for an app that holds breaks, with the countdown at zero. It doesn't include a pause with less than a minute left, since no break is on its way until reminders resume. Choose **During breaks** to keep the sloth until a short or long break starts and show the countdown until it ends. The sloth stands in for the countdown wherever this page mentions the countdown in the menu bar: click it to open the menu, and rest the pointer on it for the tooltip. With **Never**, **During breaks**, or **Near and during breaks**, the first line of the menu says how much time is left, for example **Work interval · 4:47 left** or **Short break · 0:12 left**, and it keeps counting while the menu is open. The line stays while the countdown is in the menu bar, so the menu's items don't move as the countdown comes and goes. VoiceOver reads the time left for the sloth as it does for the countdown. As the countdown does, the sloth dims behind the pause symbol while reminders are paused, and behind the moon while the work interval waits for working hours. The first line of the menu then says what holds the countdown, such as **Reminders paused until 15:30**, instead of the time left. **Restore Defaults** is available when a setting differs from its default. It asks for confirmation, then resets the settings in every section, including launch at login and banner positions on every display. The section also shows the installed version and links to the GitHub commit used to build it. **Check for Updates…** offers to install the latest release from GitHub and relaunch bradipo; bradipo never checks on its own.

### Meetings and time away

- **Defer breaks during meetings**, in the Meetings section of Settings, is on by default. The countdown keeps running during calls and dictation. If a break comes due while another app uses the microphone, or the camera while **Camera holds breaks** is on, the timer holds at zero. The menu and the countdown's tooltip name the app using the microphone, for example **Short break due · Discord is using the mic**, or say **Camera in use**. If the app can't be identified, they say **Mic in use**. The full break starts as soon as only ignored apps, if any, use the microphone, and the camera is off or doesn't hold breaks. Between breaks, even before one is due, **Take a Short Break** and **Take a Long Break** are greyed out in the menu during such a call and, unless reminders are paused, say what holds them, for example **Discord is using the mic** or **Camera in use**. While an app that holds breaks is in front, the menu and the tooltip name that app instead, and the break waits for it too: see **Apps** under [Settings](#settings). If either device turns on during a break, the reminder stays visible and the break finishes on schedule. Detection uses Core Audio and AVFoundation, so a call with both devices off can go undetected. You can turn this setting off.
- An always-on virtual camera or Desk View would hold every break and grey out the break actions in the menu. To have only the microphone hold breaks, turn off **Camera holds breaks**, below **Defer breaks during meetings**. It's on by default. While it's off, bradipo doesn't check the camera. While **Defer breaks during meetings** is off, **Camera holds breaks** is greyed out.
- Some apps, such as Discord, OBS, or a dictation tool, can keep the microphone on for hours, so breaks never come. **Ignored apps**, below **Defer breaks during meetings**, lists the apps using the microphone when you open the section or return to the Settings window, followed by the apps you already ignore. Turn one on to ignore it. The switches stay in place as you choose apps. To ignore an app that isn't using the microphone now, click **Add App…** beside the title and choose the app. Choosing an app inside another, such as Simulator inside Xcode, adds the outer app, since that's the app its recording is listed under. Ignored apps stay listed, turned on, even when they aren't running. Turn one off to stop ignoring it. While **Defer breaks during meetings** is off, **Ignored apps** is greyed out. Ignoring an app only covers the microphone: macOS doesn't tell other apps which app uses the camera, so an ignored app with the camera on still holds breaks, unless **Camera holds breaks** is off. Apps that record through a helper, such as Discord or Chrome, are listed under the app's name. Some record through a shared macOS service instead, such as Safari through `com.apple.WebKit.GPU`. Ignoring that service ignores every app that records through it. Adding such an app with **Add App…** doesn't ignore its recording: open **Ignored apps** while the app is recording, and turn on the service listed there instead.
- The countdown keeps running when you aren't typing or moving the pointer, for example while you read or watch a video.
- Locking the screen, putting the Mac or its display to sleep, or switching user sessions starts a fresh interval when you return, as does the screen saver, which macOS can start while you read.
- If the long break is next when you return and you were away for at least its length, such as for an hour at lunch, the time away counts as the long break: a new cycle starts, so the next break is short. Time away runs from when the screen locks, the screen saver starts, the Mac or its display goes to sleep, or you switch user sessions, not from when you stop typing. Time the Mac sleeps through counts, and so does time away while reminders are paused or outside working hours. Time away during the cycle's last short break ends that break, and can still count as the long break. With a short break next, time away of any length keeps your place.

### Run a script when a break starts or ends

bradipo can run a script of yours when a break starts and another when it ends, for example to pause your music when a break starts, or to keep a log of your breaks. In the Automation section of Settings, click **Choose…** beside **Run a script when a break starts** or **Run a script when a break ends** and pick a file. The row then shows the file's name, and its path when you hold the pointer over the name. Click **−** to remove the file. Until you choose one, nothing runs.

Unlike the sounds, the scripts run for every break, so the end script can undo what the start script did:

- The start script runs when a break comes due, when you start one from the menu or with a [link](#control-bradipo-from-other-apps), and when one comes back after a snooze.
- The end script runs when a break has run its full length, and when you stop or snooze it.
- It also runs when [time away](#meetings-and-time-away) ends a break, which is when you leave, not when you come back: as the screen locks, the screen saver starts, the Mac or its display goes to sleep, or you switch user sessions. So if your display goes to sleep two minutes into a five-minute break, a script that resumes your music plays it to an empty room. A script that starts as the Mac goes to sleep might only finish once it wakes.
- **Restart Timer** during a break runs neither, as the same break starts over.
- Quitting bradipo during a break doesn't run the end script, and neither does an update that relaunches it.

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

bradipo runs the file itself, not through a shell. So the file must be executable, which `chmod +x` followed by its path makes it in Terminal, and a script must start with a line that names its interpreter, such as `#!/bin/sh` or `#!/usr/bin/osascript`. If the file is missing or isn't executable, its row in Settings says so. A script that can't run for another reason, such as a first line that names a missing interpreter, shows nowhere in Settings. bradipo doesn't beep or show an alert for a script it can't run, as a break can start while you're away from the screen. It notes the reason in the system log, under the subsystem `com.marcoieni.bradipo` and the category `scripts`. macOS only shows that log to an administrator. From an administrator's account, this command in Terminal shows what bradipo noted in the last hour:

```sh
log show --last 1h --predicate 'subsystem == "com.marcoieni.bradipo" && category == "scripts"'
```

Each line gives the reason, but not the file's path, which shows as `<private>`. For a first line that names a missing interpreter, the reason ends with `No such file or directory`, though it's the interpreter that's missing, not the script.

The script gets no arguments. Apart from the two variables, its environment and its working directory are bradipo's own, not your shell's. When bradipo is opened from Finder or at login, files such as `.zshrc` aren't read, the working directory is `/`, and `PATH` is `/usr/bin:/bin:/usr/sbin:/sbin` unless you've set another with `launchctl`. So call a command that's installed elsewhere by its full path, such as `/opt/homebrew/bin/…`, or set `PATH` in the script, and name files by their full paths too. If `open` in Terminal is what launches bradipo, bradipo gets that shell's environment instead, so a script that works then can still fail after you next log in. If bradipo is already running, `open` doesn't launch it again, and its environment stays as it was.

To macOS, what the script does is bradipo's doing: the first time a script controls another app, for example with `osascript`, macOS asks whether bradipo may control that app. bradipo runs whatever file its settings name, with the permissions that macOS has given bradipo. So an app that can change bradipo's settings can choose what bradipo runs.

bradipo doesn't wait for the script and never stops it. A slow script doesn't hold up a break, and one that's still running when the next break starts or ends runs alongside the new one. What the script prints is discarded.

### Run a shortcut when a break starts or ends

bradipo can also run one of your shortcuts from the Shortcuts app when a break starts and another when it ends, for example to turn on a Focus or to pause your music. In the Automation section of Settings, choose a shortcut in the pop-up menu beside **Run a shortcut when a break starts** or **Run a shortcut when a break ends**. The menu lists your shortcuts by name, in alphabetical order. It catches up when you come back to the Settings window, so a shortcut you've just made in the Shortcuts app is there. Choose **None** to stop running one. Until you choose one, nothing runs.

The shortcuts run for the same breaks as the [scripts](#run-a-script-when-a-break-starts-or-ends), and both run if you've chosen both. The start shortcut runs whenever a break starts, also when you start one yourself and when one comes back after a snooze. The end shortcut runs whenever a break ends, also when you stop or snooze it, and when time away ends it, which is when you leave, not when you come back. **Restart Timer** during a break runs neither, and neither does quitting bradipo during a break.

bradipo runs the shortcut in the background, as the `shortcuts run` command in Terminal does, without opening the Shortcuts app. It gives the shortcut a dictionary as its input, with the event and the kind of break in the same words that a script is told them:

| Key | Value |
| --- | --- |
| `event` | `break-start` or `break-end` |
| `break` | `short` or `long`, the kind of break that started or ended |

So a short break that starts gives the shortcut `{"event":"break-start","break":"short"}`. A shortcut that doesn't use its input ignores it. To have one shortcut serve both rows, or tell short breaks from long ones, start it with the **Get Dictionary from Input** action, follow it with **Get Dictionary Value** for the key `event` or `break`, and check the value with **If**.

bradipo saves which shortcut you chose rather than its name, so it goes on running a shortcut that you rename, and the menu shows the new name. If you delete the shortcut, its row says **The shortcut is missing.** and the menu still shows the shortcut's old name until you choose another. bradipo doesn't beep or show an alert for a shortcut that's missing or that fails as it runs. It notes what went wrong in the system log, under the subsystem `com.marcoieni.bradipo` and the category `shortcuts`. From an administrator's account, this command in Terminal shows what bradipo noted in the last hour:

```sh
log show --last 1h --predicate 'subsystem == "com.marcoieni.bradipo" && category == "shortcuts"'
```

A line about a shortcut that failed names it as `<private>` and gives what Shortcuts said went wrong, such as `Error: The operation couldn’t be completed. Couldn’t find shortcut` for one that's been deleted. What Shortcuts said is noted as it is, so it can include details from the shortcut, such as its name. If the pop-up menu lists none of your shortcuts though you have some, a line that starts with `Couldn't list the shortcuts` says why.

A shortcut with an action that runs a script, such as **Run Shell Script**, fails until you turn on **Allow Running Scripts** in the Advanced settings of the Shortcuts app. The log then says that your Shortcuts security settings don't allow you to run scripting actions.

bradipo doesn't wait for the shortcut and never stops it. A slow shortcut doesn't hold up a break, and one that's still running when the next break starts or ends runs alongside the new one, even if it's the same shortcut. What the shortcut outputs is discarded. As with the scripts, an app that can change bradipo's settings can choose which of your shortcuts bradipo runs.

### Control bradipo from other apps

Other apps can run the actions in bradipo's menu by opening a `bradipo://` link. That way you can give them keyboard shortcuts in Raycast or Shortcuts, or run them from a script. If bradipo isn't running, the link opens it first.

| Link | Menu action |
| --- | --- |
| `bradipo://pause` | **Pause Reminders > Indefinitely** |
| `bradipo://pause?minutes=30` | **Pause Reminders > For 30 Minutes**, for 1 to 10080 minutes |
| `bradipo://pause?until=17:30` | **Pause Reminders > Until…** |
| `bradipo://resume` | **Resume Reminders** |
| `bradipo://toggle-pause` | **Resume Reminders** while you've paused reminders, **Pause Reminders** otherwise. It takes `minutes` or `until` too. |
| `bradipo://take-break` | **Take a Short Break** or **Take a Long Break**, whichever is next |
| `bradipo://take-long-break` | **Take a Long Break** |
| `bradipo://stop-break` | **Stop Short Break** or **Stop Long Break** |
| `bradipo://snooze-break` | **Snooze Short Break** or **Snooze Long Break** |
| `bradipo://restart-timer` | **Restart Timer** |
| `bradipo://settings` | **Settings…** |

`minutes` is a whole number from 1 to 10080, which is a week. As in the menu, the pause is rounded up to the whole minute. `until` is a time such as `9:00` or `17:30`, for the next time the clock shows it: later today, or tomorrow if it has already gone by. It can also be a date and time, such as `2026-12-01T09:00`, or one with its offset from UTC, such as `2026-12-01T09:00+01:00` or `2026-12-01T08:00Z`. Seconds are optional, and a date and time can have a fraction of a second, as in `2026-12-01T08:00:00.000Z` from JavaScript's `toISOString()`. The moment must be in the future. When the pause ends part way through a minute, as with `until=9:30:59`, the menu and the countdown's tooltip name the second too, for example **Reminders paused until 9:30:59**. A link that bradipo can't read beeps and does nothing. An action that the menu doesn't offer at the moment does nothing either, such as pausing during a break, or taking a break while reminders are paused.

To try a link in Terminal, run:

```sh
open -g "bradipo://pause?minutes=30"
```

`-g` opens the link in the background, so the app you're using keeps the keyboard. Without it, bradipo comes to the front and tries to give the keyboard back to that app, unless its Settings window is open. `bradipo://settings` opens Settings in front of your other windows, and without `-g` it also takes the keyboard. The quotes stop the shell from reading `?` as a wildcard.

- **Raycast.** Create a Quicklink with a bradipo link, or a Script Command that opens one, such as:

  ```sh
  #!/bin/sh
  # @raycast.schemaVersion 1
  # @raycast.title Pause bradipo for 30 Minutes
  # @raycast.mode silent
  open -g "bradipo://pause?minutes=30"
  ```

  Save the script as a file such as `pause-bradipo.sh` in a folder you've added to Raycast's Script Commands, and make it executable with `chmod +x pause-bradipo.sh`, or Raycast won't list it. Then give the Quicklink or the Script Command a hotkey in Raycast's settings.
- **Shortcuts.** Make a shortcut with the **Open URLs** action and a bradipo link. In the shortcut's details, click **Add Keyboard Shortcut** and press the keys you want. For the other way around, to have bradipo run a shortcut when a break starts or ends, see [Run a shortcut when a break starts or ends](#run-a-shortcut-when-a-break-starts-or-ends).

Links can only run these actions. They can't change settings or quit bradipo, and they don't send anything back. So a link can't choose or change the [scripts](#run-a-script-when-a-break-starts-or-ends) and [shortcuts](#run-a-shortcut-when-a-break-starts-or-ends) that run when a break starts or ends. But a link that starts, stops or snoozes a break runs the script and the shortcut you've chosen for that, as the menu does. Web pages can open links too, and so make your own script or shortcut run, but browsers usually ask you first, unless you've let the site open such links without asking.

### Install

bradipo runs on macOS 26 or later. Releases through 0.1.2 require macOS 27.2.1 or later. Release builds are for Apple silicon. To install the latest release, run this in Terminal:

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

#### Install with Homebrew

If bradipo is already in Applications and you installed it without Homebrew, quit it and move it to the Trash first. You keep your settings, though you might need to turn Launch at login back on. Then run:

```sh
brew install --cask marcoieni/tap/bradipo
```

The cask removes the quarantine that Homebrew adds, so macOS skips its check, as it does with the Terminal command. Install it only if you trust this repository and [the tap](https://github.com/marcoieni/homebrew-tap).

To update, run `brew upgrade --cask marcoieni/tap/bradipo`. With the short name, Homebrew can take a day to notice a new release. To uninstall, run `brew uninstall --cask bradipo`, or add `--zap` to delete your settings too.

#### Install from the disk image

Download `bradipo-<version>.dmg` from the [latest release](https://github.com/marcoieni/bradipo/releases/latest), open it, and drag bradipo into Applications.

macOS blocks bradipo the first time you open each newly downloaded version. In the warning, click **Done**, not **Move to Trash**. Then open **System Settings > Privacy & Security**, click **Open Anyway** next to the message about bradipo, and confirm. If macOS instead reports that bradipo is damaged and you downloaded it from this repository's [Releases](https://github.com/marcoieni/bradipo/releases) page, remove the download quarantine in Terminal:

```sh
xattr -dr com.apple.quarantine /Applications/bradipo.app
```

If your copy came from anywhere else, move it to the Trash and download it again from the Releases page. If you update from a new disk image, allow that version the same way. Versions installed with **Check for Updates…** don't need this step.

### Build and run

Building requires a Mac with Swift 6.4 from Xcode or the Command Line Tools. The app uses Apple frameworks and builds without downloading any packages.

```sh
./scripts/build-app.sh
open .build/bradipo.app
```

To install it, drag the built `bradipo.app` into Applications.

bradipo's text is in `Sources/BradipoCore/Resources`, in a strings table for each language, whose keys are the English text. `swift test` checks that the table of each other language has a string for each English one, with the same arguments. A new language needs its table there and its code in `CFBundleLocalizations` in `Resources/Info.plist`, which the tests also check.

The menu bar uses a monochrome sloth in `Resources/MenuBarSloth.svg`. macOS tints it to match the menu bar. The break card uses the color illustration in `Resources/Sloth.svg`. The app icon, `Resources/bradipo.icns`, is that illustration on a blue square. After changing the color illustration, run `./scripts/make-icon.swift` to draw the app icon again, and commit both files.

### Test

Run `swift test` with Xcode selected. With the standalone Command Line Tools, supply the bundled Swift Testing plug-in path.

```sh
swift test -Xswiftc -plugin-path -Xswiftc "$(xcode-select -p)/usr/lib/swift/host/plugins/testing"
```

### Release

Push a tag of the form `vMAJOR.MINOR.PATCH`:

```sh
git tag v0.2.0
git push origin v0.2.0
```

The release workflow runs the tests, builds bradipo with the tag's version, and publishes `bradipo-0.2.0.dmg` and `bradipo.tar.gz` on a GitHub release for the tag. Before publishing, it checks the signature, version, commit and identifier of the app in both files, that the app has the strings table of each language, and the disk image's shortcut to Applications. The archive is for the Terminal command in [Install](#install) and **Check for Updates…**, so its name stays the same in every release. The app ships without debug symbols. For function names and lines in a crash report from a release, download the `bradipo-v0.2.0-dSYM` artifact of its workflow run. GitHub keeps it for the repository's artifact retention period, 90 days by default. A local build writes the symbols to `.build/release/bradipo.dSYM`. You don't need to edit `Resources/Info.plist`; its version only applies to local builds. To package and check a local build the same way, run `./scripts/build-app.sh 0.2.0`, then `./scripts/package-dmg.sh`, `./scripts/package-tarball.sh`, and `./scripts/verify-archive.sh 0.2.0`.

The cask lives in [marcoieni/homebrew-tap](https://github.com/marcoieni/homebrew-tap). After publishing, the **Update the Homebrew cask** job commits the new version and the checksum of the disk image there. It pushes with the `HOMEBREW_TAP_DEPLOY_KEY` secret, the private half of a deploy key with write access to the tap. If that job fails, re-run only the failed job.

Releases are signed ad hoc and not notarized, which is why users of the disk image need the Gatekeeper step in [Install from the disk image](#install-from-the-disk-image). Notarizing requires a paid Apple Developer ID.
