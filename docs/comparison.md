# Comparison with other break reminders

This page compares bradipo with other break-reminder apps that run on macOS: what they cost, how big they are, how much memory and CPU they use while you're away from the Mac with its screen locked, and which features they have. The data was collected on 10 December 2026, for the version of each app named in the first table. Apps change, so check an app's own page before you choose it.

## How the apps were chosen

The apps come from three places, all checked on 10 December 2026:

- **GitHub:** repository searches for "break reminder", "break timer", "eye strain", "take breaks", "screen break" and "rest reminder" in names, descriptions and topics, and the repositories with the topics `break-reminder`, `break-timer`, `eye-care`, `rsi`, `rsi-prevention`, `20-20-20` and `pomodoro-break`, sorted by stars. The tables have every app in the results that is mainly a break reminder, has at least 100 stars and a license, and has a macOS build in its latest release.
- **Mac App Store:** the first six apps that the [iTunes Search API](https://itunes.apple.com/search?term=break%20reminder&entity=macSoftware&country=us) returns for "break reminder" in the US store.
- **Comparison pages:** DeskRest, which both LookAway and Eye Monitor compare themselves with on their sites.

Pause, Repose and Kaskas, three small apps built with SwiftUI and AppKit like bradipo, were added to compare apps made the same way. Results that aren't about breaks, such as color themes, libraries and other timers, were left out. [Not included](#not-included) lists apps you might expect here, and why they aren't.

## At a glance

| App | Version compared | Open source | Price | Download | RAM (screen locked) | CPU (screen locked) | macOS | Languages | Platforms | Notarized |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| bradipo | 0.1.5 (2026-12-10) | ✅ 1 ★ | Free | 2.6 MB (DMG) | 16.0 MB | <0.01 % | 26 | 50 | macOS | ❌ <sup>1</sup> |
| [Stretchly](https://github.com/hovancik/stretchly) | 1.22.1 (2026-08-13) | ✅ 6,689 ★ | Free <sup>2</sup> | 185 MB (DMG) | 102.4 MB | 0.44 % | 12 | 51 | macOS, Windows, Linux, FreeBSD | ❌ <sup>3</sup> |
| [BreakTimer](https://breaktimer.app) | 2.0.3 (2025-11-13) | ✅ 1,617 ★ | Free | 209 MB (DMG) | 107.2 MB | 0.40 % | 11 | 1 | macOS, Windows, Linux | ✅ |
| [PawPal](https://github.com/zebangeth/PawPal) | 0.3.1 (2026-06-02) | ✅ 585 ★ | Free | 137 MB (DMG) | 105.1 MB <sup>4</sup> | 12.97 % <sup>4</sup> | 12 | 2 | macOS, Windows | ✅ |
| [Health Reminder](https://github.com/kaima2022/Health-reminder) | 1.9.2 (2026-10-22) | ✅ 303 ★ | Free | 7.5 MB (DMG) | 70.8 MB | 1.74 % | 11 | 2 | macOS, Windows, Linux | ❌ <sup>3</sup> |
| [Blink Eye](https://blinkeye.app) | 2.9.3 (2026-11-19) | source available <sup>5</sup>, 265 ★ | Free, premium from $9.99 a year <sup>6</sup> | 15 MB (DMG) | 120.6 MB | 0.23 % | 11 | 38 | macOS, Windows, Linux | ✅ |
| [ZenBreak](https://github.com/Giuliopime/ZenBreak) | 1.0.3 (2024-09-01) <sup>7</sup> | ✅ 139 ★ | Free | 2.7 MB (zip) | see note <sup>7</sup> | see note <sup>7</sup> | 13.2 | 1 | macOS, Windows, Linux | ❌ <sup>7</sup> |
| [Sane Break](https://allanchain.github.io/sane-break/) | 0.10.7 (2026-11-03) | ✅ 110 ★ | Free | 11 MB (DMG) | 26.1 MB | 1.34 % | 13 <sup>8</sup> | 15 | macOS, Windows, Linux | ✅ |
| [Repose](https://github.com/fikrikarim/repose) | 1.1.1 (2026-04-01) | ✅ 34 ★ | Free | 1.6 MB (DMG) | 18.4 MB | 1.92 % | 13 | 1 | macOS | ✅ |
| [Kaskas](https://github.com/ramazanberkozbek/kaskas) | 0.4.0 (2026-12-01) | ✅ 23 ★ | Free | 13 MB (DMG) | 18.5 MB | 0.60 % | 15 | 4 | macOS | ✅ |
| [Time Out](https://dejal.com/timeout/) | 4.1 (2026-11-20) | ❌ | Free, premium extras <sup>9</sup> | 12 MB (zip) | 44.4 MB <sup>10</sup> | 3.43 % <sup>10</sup> | 26 | 1 | macOS | ✅ |
| [LookAway](https://lookaway.com) | 2.5.2 (2026-12-03) | ❌ | From $19 direct after a 7-day trial <sup>11</sup> | 56 MB (DMG) | see note <sup>12</sup> | see note <sup>12</sup> | 13 | 8 | macOS <sup>13</sup> | ✅ |
| [Take a break](https://apps.apple.com/us/app/take-a-break-timer-reminder/id1457158844) | 1.8 (2026-06-23) | ❌ | Free, Pro $1.99 (features unverified) <sup>14</sup> | 4.1 MB (App Store) | not measured <sup>15</sup> | not measured <sup>15</sup> | 12 | 3 | macOS | App Store |
| [Morph Rest](https://apps.apple.com/us/app/morph-rest-break-reminder/id6474056217) | 2.1.2 (2026-09-08) | ❌ | Free, membership $0.99 a month, $2.99 for 3 months or $7.99 a year | 14 MB (App Store) | not measured <sup>15</sup> | not measured <sup>15</sup> | 11 <sup>16</sup> | 5 | macOS | App Store |
| [Eye Monitor](https://eyemonitor.app) | 3.0.93 (2026-11-25) | ❌ | Free, Pro $2.99 a year or $9.99 | 10 MB (App Store) | not measured <sup>15</sup> | not measured <sup>15</sup> | 12 | 4 | macOS <sup>13</sup> | App Store |
| [Intermission](https://tryintermission.com) | 4.0 (2026-09-16) | ❌ | $7.99 after a 7-day trial | 16 MB (App Store) | not measured <sup>15</sup> | not measured <sup>15</sup> | 13 | 12 | macOS | App Store |
| [DeskRest](https://deskrest.com) | 1.22.0 (2026-11-14) | ❌ | From $24.99 direct after a 7-day trial <sup>17</sup> | 10 MB (DMG) | not measured <sup>18</sup> | not measured <sup>18</sup> | 14.2 | 2 | macOS | ✅ |
| [Pause](https://harshil.net/pause) | 2.3.2 (2025-06-07) | ❌ | Free | 3.0 MB (App Store) | not measured <sup>15</sup> | not measured <sup>15</sup> | 14.6 | 2 | macOS | App Store |

- **Version compared** is the latest release on 10 December 2026 and the date of its GitHub release or, for apps without one, of its App Store version.
- **Open source** gives the stars of the GitHub repository on 10 December 2026.
- **Price** is the regular price. **direct** marks the price on the developer's site, for apps whose App Store edition is sold another way, and the notes give their App Store prices. Sales running on 10 December 2026 are in the notes too.
- **Download** is the size of the file for Apple silicon on the app's download page, a disk image (DMG) or a zip archive, or the size the App Store lists for apps sold only there. The size of the app once installed is under [Build and distribution](#build-and-distribution).
- **RAM (screen locked)** is the physical footprint of all of the app's processes, and **CPU (screen locked)** is their average use of one CPU core over 5 minutes, both while the Mac's screen was locked and nobody used it, as when you're away from the Mac. See [How this was measured](#how-this-was-measured).
- **Paused timers:** with the screen locked, bradipo and Sane Break paused their timers, Health Reminder kept its timers at their full lengths because it resets them after 5 minutes without input, and Time Out's timer kept running, so a break had started by the end of one of its runs. The other apps weren't checked.
- **macOS** is the oldest macOS version that the app's Apple silicon build runs on, from the app itself or its App Store page.
- **Languages** counts the languages you can choose in the app's language setting, for the apps that have one (Stretchly, Sane Break, Blink Eye, PawPal and Health Reminder), and otherwise the languages of the app's own text: the translations it ships, or the App Store's list for apps whose code isn't public.
- **Notarized** says whether the downloaded app passes Gatekeeper as notarized by Apple. "App Store" marks apps that Apple distributes itself.

1. bradipo is signed ad hoc and not notarized, so macOS blocks a downloaded copy the first time you open it until you allow it in **System Settings > Privacy & Security**. Its signature is valid: `codesign --verify --deep --strict` accepts it. bradipo's Homebrew cask and Terminal install, and its **Check for Updates…**, skip the Gatekeeper step.
2. Some of Stretchly's preferences are in a Contributor Preferences window for people who contribute code, translations or money through GitHub Sponsors or Patreon. Each of them can also be set by editing the preferences file.
3. Stretchly and Health Reminder have only the ad hoc signature that the linker adds to an executable, so `codesign --verify --deep --strict` rejects the app, and Stretchly's README calls it unsigned. macOS blocks them the first time you open them, as for bradipo. Homebrew's own `stretchly` cask was disabled on 1 September 2026 because it fails Homebrew's Gatekeeper check, and Stretchly's README now points to its own tap.
4. PawPal's dog is always on screen, in a window of 220 × 340 points that stays above other windows, so these numbers are for its normal state. Most of its CPU time was in its GPU and renderer processes.
5. Blink Eye's license is the GPL-3.0 with added terms: "You may freely use, copy, modify, and distribute the software for non-commercial purposes only", and commercial use needs the author's written permission. That makes it source available rather than open source as the Open Source Initiative defines it.
6. Blink Eye is free, and its premium features work for 7 days from its first launch. Premium's regular price is $9.99 for a year or $28.99 for life on one device, $16.99 or $49.99 on two, and $39.99 or $109.99 on five. On 10 December 2026, a 60 % sale that ran until 23:59 UTC that day brought it down to $4.00 for a year or $11.60 for life on one device.
7. ZenBreak's 1.0.3 release from September 2024 had no Mac build until two zips were added to it on 5 March 2026. Both hold an Xcode debug build of a Mac app that calls itself 1.0.0, the version on the Mac App Store since 26 October 2023. One isn't signed at all; the other, which was measured, is signed with an Apple Development certificate. Gatekeeper rejects both. ZenBreak starts switched off, and it could only be measured that way, so its numbers are under [How this was measured](#how-this-was-measured) instead.
8. Sane Break needs macOS 13: its build settings, its executable and its release notes say so. Its Info.plist and its App Store page say macOS 12.
9. Time Out is free, with a trial of its premium features. A supporter purchase keeps the premium features of that time: $4.99 for 3 months, $9.99 for 6 months, $19.99 for 12 months, or $79.99 for life. The App Store edition also sells them by subscription at $1.99 a month or $19.99 a year.
10. Time Out opened its settings window at each launch, and it couldn't be closed while the screen was locked, so these numbers include a window that would normally be closed. See [How this was measured](#how-this-was-measured).
11. LookAway has no free tier, but its site offers a 7-day free trial. Then it's $19 for one Mac or $29 for two, each with a year of updates, or $99 for five Macs with updates for life. The App Store edition is a free download with purchases of $4.99 a month, $14.99 a year, or $49.99 for life.
12. LookAway had been tried on the Mac used for this page before, so its trial had ended, and its timer couldn't be shown to run while it was measured. Its numbers are under [How this was measured](#how-this-was-measured) instead.
13. LookAway and Eye Monitor are Mac apps. Each also has an iPhone and iPad app that works with the Mac app.
14. Take a break's App Store page lists an **Unlock Pro Features** purchase but doesn't say what it unlocks.
15. Sold only on the Mac App Store, which can't install apps on the Mac used for the measurements.
16. The App Store lists macOS 10.15 for Morph Rest as a whole, but no Apple silicon Mac runs a macOS older than 11.
17. DeskRest's site sells it for life after a 7-day trial, at regular prices of $24.99 for one Mac, $39.99 for two or $74.99 for five. On 10 December 2026, its pricing page showed a Black Friday sale at 80 % off: $5.00, $8.00 and $15.00. The App Store edition is a free download with in-app purchases, listed at $1.99 to $9.99 a year or $3.99 to $22.99 for life.
18. DeskRest also has a notarized download on its site, but that copy activates its trial through its developer's server, so it wasn't run for this page.

## Build and distribution

| App | License | Built with | Processors | Size on disk | Get it from | Updates |
| --- | --- | --- | --- | --- | --- | --- |
| bradipo | MIT | Swift (SwiftUI, AppKit) | Apple silicon | 5.1 MB | GitHub, Homebrew tap | **Check for Updates…** in Settings <sup>19</sup> |
| Stretchly | BSD-2-Clause | Electron 43 | Apple silicon or Intel build | 391 MB | GitHub, Homebrew tap | Tells you a new version is out <sup>20</sup> |
| BreakTimer | GPL-3.0-or-later | Electron 37 | Universal | 480 MB | GitHub, Homebrew | Automatic |
| PawPal | MIT (code) <sup>21</sup> | Electron 39 | Apple silicon or Intel build | 301 MB | GitHub | Checks when you ask <sup>22</sup> |
| Health Reminder | MIT | Tauri 2 (Rust, JavaScript) | Apple silicon or Intel build | 21 MB | GitHub | None on macOS <sup>23</sup> |
| Blink Eye | GPL-3.0 with added terms <sup>5</sup> | Tauri 2 (Rust, React) | Apple silicon or Intel build | 34 MB | GitHub, Homebrew tap | Asks, then installs <sup>24</sup> |
| ZenBreak | GPL-3.0 | Swift (SwiftUI, AppKit), Kotlin Multiplatform core | Apple silicon | 11 MB | GitHub, App Store | None <sup>25</sup> |
| Sane Break | GPL-3.0-or-later | Qt 6, C++ | Apple silicon or Intel build | 28 MB | GitHub, Homebrew tap, App Store | Through Homebrew or the App Store |
| Repose | MIT | Swift (SwiftUI, AppKit) | Universal | 3.5 MB | GitHub | Automatic (Sparkle) |
| Kaskas | GPL-2.0 | Swift (SwiftUI, AppKit) | Universal | 31 MB | GitHub | None |
| Time Out | Proprietary | Native (AppKit, SwiftUI) <sup>26</sup> | Universal | 25 MB | Dejal's site, Homebrew, App Store, Setapp | Automatic (Sparkle) |
| LookAway | Proprietary | Native (AppKit, SwiftUI) <sup>26</sup> | Universal | 84 MB | LookAway's site, Homebrew, App Store, Setapp | Automatic (Sparkle) |
| Take a break | Proprietary | ? | Apple silicon and Intel <sup>27</sup> | ? | App Store | App Store |
| Morph Rest | Proprietary | ? | ? | ? | App Store | App Store |
| Eye Monitor | Proprietary | ? | ? | ? | App Store | App Store |
| Intermission | Proprietary | ? | Universal | ? | App Store | App Store |
| DeskRest | Proprietary | Native (AppKit, SwiftUI) <sup>26</sup> | Universal | 21 MB | DeskRest's site, App Store | Automatic (Sparkle) |
| Pause | Proprietary | SwiftUI, AppKit <sup>28</sup> | ? | ? | App Store | App Store |

- **Processors** and **Size on disk** come from the downloaded app: `lipo -archs` on its executable and `du -sk` on the `.app`. "Apple silicon or Intel build" means a separate download for each. Intermission says on its site that it's Universal. The App Store pages of the other App Store apps don't say.
- **Homebrew** means a cask in Homebrew's own repository, and **Homebrew tap** a cask in the developer's own tap.

19. bradipo never checks for updates on its own. **Check for Updates…** downloads and installs the new version when you choose it, and Homebrew updates it with `brew upgrade`.
20. Stretchly checks GitHub for a new version and adds a menu item that opens its download page.
21. PawPal's code is under the MIT License, but its `ASSET_LICENSE.md` says that the pet animations it bundles "are not automatically covered by the MIT License unless a specific asset source explicitly grants MIT-compatible rights".
22. PawPal checks GitHub when you choose **Check for Updates**, and offers to open the download page. Checking at launch is a setting, off by default.
23. Health Reminder checks for an update at every launch and installs one when you click **Update Now**, but the update file of version 1.9.2 lists only its Windows and Linux builds, so a Mac copy has no update to install.
24. Blink Eye checks at launch and every 6 hours, and installs an update when you click. Its Homebrew tap still had version 2.8.0.
25. ZenBreak has no updater. Its App Store copy updates through the App Store, but it hasn't changed since 2023.
26. From the frameworks the app links. Its source isn't public.
27. Take a break's release notes for 1.8 say "Support Apple Silicon", and its App Store page doesn't require a chip.
28. From its author's [introduction](https://harshil.net/blog/introducing-pause/): "The UI is done in SwiftUI and AppKit."

## Features

- ✅ The app has it.
- ❌ It doesn't. For the open-source and source-available apps, that was checked in the code of the version compared. For the others, the app's documentation of that area doesn't list it.
- **?** The app's site and its App Store page don't say.
- **paid** Only with a purchase. Where the free version does part of it, the cell says partial and the note says what a purchase adds.
- **option** A setting can turn it on.
- **manual** A focus or meeting mode of the app's own that you turn on yourself. A plain pause doesn't count.
- **configurable** The app has no such feature, but you can build it from its other settings.
- **end only** A sound only when a break ends.
- **today only** Today's counts, but no earlier days.
- **partial** and the other values are explained in the notes below the tables.

### Open-source and source-available apps

| Feature | bradipo | Stretchly | BreakTimer | PawPal | Health Reminder | Blink Eye | ZenBreak | Sane Break | Repose | Kaskas |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Breaks let you keep typing and clicking <sup>29</sup> | ✅ | partial | option | ✅ | ❌ | ❌ | option | partial | ❌ | ❌ |
| Full-screen breaks | ❌ | ✅ | ✅ | ❌ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| Strict breaks that can't be ended early <sup>30</sup> | ❌ | ✅ | partial | ❌ | ✅ | ✅ | partial | partial | ✅ | ❌ |
| Short and long breaks | ✅ | ✅ | ❌ | ❌ | ✅ <sup>31</sup> | ❌ | ❌ | ✅ | ❌ | ✅ |
| Your own break messages <sup>32</sup> | ✅ | partial | ✅ | ❌ | ✅ | ✅ | ✅ | ✅ | ❌ | ❌ |
| Built-in break ideas <sup>33</sup> | ✅ | ✅ | partial | partial | partial | partial | partial | ❌ | partial | partial |
| Snooze or postpone a break | ✅ | ✅ | ✅ | ✅ | ✅ | ❌ | ✅ | ✅ | ❌ | ✅ |
| Skip or end a break early | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | partial <sup>34</sup> | ✅ | ✅ |
| Add or remove minutes during a break <sup>35</sup> | ✅ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | partial | ❌ | ❌ |
| Warning before a break <sup>36</sup> | ❌ | ✅ | ✅ | ✅ | ✅ | ✅ | ❌ | ✅ | ❌ | ✅ |
| Sounds <sup>37</sup> | ✅ | ✅ | ✅ | ❌ | ✅ | paid | ❌ | ✅ | ✅ | ✅ |
| Time away counts as a break or restarts the timer <sup>38</sup> | lock, sleep | ✅ | ✅ | ❌ | ✅ | partial | ❌ | ✅ | ✅ | ✅ |
| Waits while the mic or camera is in use <sup>39</sup> | ✅ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | manual | ✅ | ✅ |
| Waits while apps you choose are open or in front <sup>40</sup> | ✅ | partial | ❌ | ❌ | ❌ | ❌ | ❌ | ✅ | ❌ | ❌ |
| Waits in full-screen apps or during a Focus <sup>41</sup> | ❌ | ✅ | ❌ | manual | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ |
| Working hours | ✅ | ❌ | ✅ | ❌ | ❌ | paid | ❌ | ❌ | ❌ | ✅ |
| Break history or statistics <sup>42</sup> | ✅ | ❌ | ❌ | today only | today only | ✅ | ❌ | ✅ | ❌ | ✅ |
| Runs a script or shortcut when a break starts or ends <sup>43</sup> | ✅ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ |
| Other apps can control it <sup>44</sup> | ✅ | ✅ | ❌ | ❌ | ❌ | ❌ | ❌ | ✅ | ❌ | ❌ |
| Countdown in the menu bar <sup>45</sup> | ✅ | ✅ | ❌ | ❌ | ❌ | ❌ | ❌ | partial | ✅ | ✅ |
| Eye, posture, water or movement reminders of their own <sup>46</sup> | ❌ | ❌ | ❌ | ✅ | ❌ | ❌ | ❌ | ❌ | ❌ | ✅ |
| iPhone companion app | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ |

### Other apps

| Feature | bradipo | Time Out | LookAway | Take a break <sup>47</sup> | Morph Rest <sup>47</sup> | Eye Monitor | Intermission | DeskRest | Pause |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Breaks let you keep typing and clicking <sup>29</sup> | ✅ | option | ❌ | ? | ? | option | option | ❌ | partial |
| Full-screen breaks | ❌ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| Strict breaks that can't be ended early <sup>30</sup> | ❌ | partial | ✅ | partial | partial | partial | ✅ | ✅ | ? |
| Short and long breaks | ✅ | ✅ | ✅ | ✅ | ? | ❌ | ❌ | ✅ | ❌ |
| Your own break messages <sup>32</sup> | ✅ | partial | ✅ | ✅ | ? | paid | ✅ | ✅ | ✅ |
| Built-in break ideas <sup>33</sup> | ✅ | paid | ✅ | partial | partial | ❌ | partial | ✅ | ✅ |
| Snooze or postpone a break | ✅ | ✅ | ✅ | ? | ✅ | partial <sup>48</sup> | ✅ | ✅ | ? |
| Skip or end a break early | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| Add or remove minutes during a break <sup>35</sup> | ✅ | ❌ | ? | ? | ? | ? | ? | ? | ❌ |
| Warning before a break <sup>36</sup> | ❌ | ✅ | ✅ | ? | ✅ | ✅ | ✅ | ✅ | ✅ |
| Sounds <sup>37</sup> | ✅ | ✅ | ✅ | end only | ✅ | end only | ✅ | ✅ | ✅ |
| Time away counts as a break or restarts the timer <sup>38</sup> | lock, sleep | ✅ | ✅ | partial | ? | ✅ | ✅ | ✅ | ? |
| Waits while the mic or camera is in use <sup>39</sup> | ✅ | paid | ✅ | ? | ? | ❌ | ✅ | ✅ | ? |
| Waits while apps you choose are open or in front <sup>40</sup> | ✅ | ✅ | ✅ | ? | ? | ❌ | ❌ | ❌ | ? |
| Waits in full-screen apps or during a Focus <sup>41</sup> | ❌ | ✅ | ✅ | ? | ? | ❌ | ✅ | ✅ | ❌ |
| Working hours | ✅ | paid | ✅ | ? | ? | ? | ? | ✅ | ? |
| Break history or statistics <sup>42</sup> | ✅ | paid | ✅ | ? | paid | ✅ | ✅ | ✅ | ? |
| Runs a script or shortcut when a break starts or ends <sup>43</sup> | ✅ | ✅ | ✅ | ? | ? | ? | ? | ? | ? |
| Other apps can control it <sup>44</sup> | ✅ | ✅ | ✅ | ? | ? | ? | ? | ✅ | ✅ |
| Countdown in the menu bar <sup>45</sup> | ✅ | paid | ✅ | ✅ | ? | partial | ? | ✅ | ❌ |
| Eye, posture, water or movement reminders of their own <sup>46</sup> | ❌ | configurable | ✅ | ❌ | ? | ❌ | ❌ | ✅ | ❌ |
| iPhone companion app | ❌ | ❌ | ✅ | ❌ | ❌ | paid | ❌ | ❌ | ❌ |

29. bradipo shows a glow around the screen and a banner, and PawPal's dog walks in a small window that never takes the keyboard. BreakTimer can turn off its backdrop, which leaves a 500 × 300 window that doesn't take the keyboard, or show a notification. Time Out's free **None** theme shows only a small control panel. ZenBreak and Intermission can show a notification instead, and Eye Monitor a small window or a notification. **partial:** Stretchly's break window doesn't take the keyboard, but covers most of the screen. Sane Break starts a break that comes while you're working with a small window you can click through, and goes full screen once you stop. Pause can remind you with a notification and let you start the break yourself, but the break covers the screen.
30. ✅ means the app can be set so that a running break offers no way to end it early: not in its window, its buttons or its keys, and not in the app's own menu. Quitting, restarting or killing the app, or a command-line tool, doesn't count. Stretchly needs postponing turned off as well as strict mode, and Health Reminder needs **Force Rest Mode** and a snooze limit of 0. LookAway's hardcore mode covers its regular breaks, but since version 2.5.0 custom breaks always offer **End Break**. Repose's menu can restart its timer, but its break covers the menu bar. Kaskas always shows **Snooze** and **Skip** in its breaks. **partial:** BreakTimer can turn off snoozing, skipping and ending a break early, but its menu can still disable breaks, which ends a running one. ZenBreak can hide its Skip and Snooze buttons, but its break leaves the menu bar uncovered, and **Reset break** in its menu ends a break. Time Out's free version can hide its postpone and skip buttons, and hiding its other controls, such as **Pause**, **Reset** and **Disable**, is premium. A Sane Break break starts full screen if you haven't typed or moved the mouse in the 2 seconds before it, and otherwise as a small window that goes full screen when you stop working, or as a forced break when its flash time runs out. On macOS, the full-screen window covers the menu bar. Working again in the first seconds of a full-screen break that isn't forced sends it back to the small window, whatever the exit limit. Setting **Max number of force break exits** to 0 removes the exit button from forced breaks, and setting the longest postponement to 0 leaves nothing to postpone by, but while the small window shows, the menu can still switch a big break to a small one. Eye Monitor can hide its Skip button, but its docs don't say whether its Esc key and skip shortcut still work then. Take a break can hide its Skip button since version 1.3, and Morph Rest's strict mode can turn off delaying and skipping, but their pages don't say whether anything else ends a break.
31. Each of Health Reminder's reminders has its own interval and length, so you can add a long one. Its three default reminders all last 60 seconds.
32. ✅ means your own text appears on the break screen, and partial means it appears only somewhere else, such as a notification, or only in a limited way. Stretchly is partial because its own texts can be set only by editing its preferences file, although they then appear on the break screen, and Contributor Preferences only has a switch to use them. Health Reminder shows the title of a reminder you add as the headline of its break. Time Out is partial: its free actions can show a notification with your own title and message, or add a button with a title of your own to the break's control panel, but a theme with your own text on the break screen is premium.
33. ✅ means a list of suggestions, such as stretches, that the app picks from for its breaks, and partial means one fixed suggestion. For apps whose code isn't public, partial means that their screenshots and site show only one suggestion for each kind of break. bradipo comes with 8 phrases, such as **March in place at a comfortable pace**, and Stretchly with 87 break ideas, 51 for its mini breaks and 36 for its long breaks. LookAway's app holds lists of prompts for its short and long breaks, such as "Look far away and let your eyes wander until we're back". DeskRest comes with default exercises, which it shuffles each day, and Pause with "a few" activity suggestions, but neither says how many. BreakTimer's default message is "Rest your eyes. Stretch your legs. Breathe. Relax.", and PawPal's 4 reminder lines all ask for a short walk. Health Reminder has one line for each of its default reminders, such as "Give your eyes a break, look at something far away~". Blink Eye, ZenBreak, Repose and Kaskas each show one line, such as Repose's "Look away from the screen, stretch, and re-pose". Take a break's screenshots show **Look Far Away** for its short break and **Relax your shoulder** for its long one, and Intermission's show **Look Away**. Morph Rest's show a suggestion to meditate from its **Rest quotes** theme, which may hold more suggestions than the one shown. Sane Break's default messages, such as "Time for a small break", don't suggest anything to do, and neither do Eye Monitor's Mac breaks in its screenshots, which say **It's break time** or **Take a break**. Its "It's time to step away and rest" is the notification its iPhone app shows. Time Out's exercise themes come from its catalog, which is premium.
34. Sane Break has no skip button: you leave a break with a limited number of exits and then postpone it.
35. bradipo's minus and plus make a running break shorter or longer. During a long break, Sane Break can switch to a small break, which starts over at that length. Other apps can instead keep the break screen up once the time is over: Stretchly (in its preferences file), Time Out (premium), LookAway (since 2.4.5) and Pause until you end the break, Health Reminder (with **Auto Unlock After Countdown** turned off) until you confirm, and Sane Break (with **Close windows right after small break ends** or **…big break ends** turned off) until you come back. Morph Rest has **Keep screen after rest ends**, but its page doesn't say what then closes the screen. LookAway also has a shortcut that adds a minute to its timer, but its docs don't say whether it works during a break.
36. An alert, notification or sound before the break starts. bradipo shows none, but it can show its countdown in the menu bar from a minute before a break. PawPal's dog asks you to stand up, and its timed break starts only when you say you have. Pause shows a notification first, and its break starts when you click it or after a 5-second countdown.
37. Blink Eye's only sound plays at the end of a break, and needs premium.
38. bradipo counts the time the screen is locked, the screen saver runs, the Mac or its display sleeps, or you switch to another user. It doesn't notice when you only stop using the keyboard and mouse, which Stretchly, BreakTimer, Sane Break, Time Out, Repose, Kaskas, Health Reminder and DeskRest do after a few minutes. Take a break pauses its countdown after 5 minutes without mouse activity, and Blink Eye while every display sleeps, but neither counts that time as a break.
39. Sane Break has a meeting mode that you turn on yourself. Time Out's rules for FaceTime, Teams and Zoom are premium.
40. bradipo waits while a chosen app is in front. Time Out and LookAway can wait while it's in front or while it's open, and Sane Break while it's running. Stretchly can wait while an app is running only through `appExclusions` in its preferences file.
41. ✅ means the app notices a Focus or a full-screen app on its own. PawPal holds its reminders during its own focus sessions. Pause's Flow mode, which its author first called Focus Mode, only stops break notifications until you turn it off, like a pause, so it isn't counted. bradipo can't tell when a Focus is on, but a Shortcuts automation can pause it when a Focus turns on, with one of its [links](links.md#pause-reminders-during-a-focus), and the other apps in the "Other apps can control it" row may allow the same. Stretchly waits during Do Not Disturb. Time Out's Focus rule is free and its full-screen rule premium. Intermission waits in full-screen apps, during video, and while the screen is shared or recorded. DeskRest steps aside during a Focus. Kaskas holds a break while you're typing or a browser plays video, which this row doesn't count.
42. Eye Monitor shows the last 7 days for free, and longer ranges with Pro. bradipo keeps 7 days. Morph Rest's statistics are for members.
43. Sane Break's code gained scripts that run on break events after version 0.10.7. DeskRest's pages that compare it with other apps say it runs shortcuts during breaks, but its documentation and release notes don't.
44. bradipo: `bradipo://` links. Stretchly and Sane Break: a command-line tool. Time Out: `timeout://` links and Shortcuts actions. LookAway: AppleScript and Shortcuts actions. Pause: Shortcuts actions. DeskRest: Shortcuts and Siri actions.
45. bradipo's countdown is off by default, and can be shown always, near and during breaks, or only during breaks. Stretchly draws the minutes left into its menu bar icon, and Sane Break shows a ring that empties as the break nears. Eye Monitor's menu bar shows a fatigue level and your screen time. In Time Out, showing the countdown in the menu bar is a supporter reward. Blink Eye and Health Reminder show the time left only in their menu or its tooltip.
46. Recurring reminders about your body, such as to blink, sit up, drink water or move, that the app offers as such, on a timer of their own. A reminder that opens the app's own break screen counts as a break, and reminders about to-do tasks don't count. LookAway has posture and blink reminders, and reminders of your own. DeskRest flashes the screen to remind you of your posture, PawPal reminds you to drink water, and Kaskas reminds you to rest your eyes, on a dimmed screen for a few seconds or beside the pointer, apart from its breaks. Health Reminder's water and eye-rest reminders open the same full-screen break as its sitting reminder, so they're breaks. Blink Eye's to-do list reminds you at or before a task's due time, and once a day, at a time between 09:00 and 18:00, about a task you haven't finished, but those are reminders about to-do tasks. Health Reminder's floating window can count down to a time you set, but it reminds you only once. Time Out has none, but Dejal's blog shows how to make one: a break with no length that repeats, with actions that show a notification. The free version allows one action per break, enough for one repeating reminder, and the blog's pair of reminders, to stand up and then to sit down, needs premium.
47. Take a break's App Store page doesn't say what its Pro purchase unlocks, so any ✅ in its column may need it. Morph Rest's only sources are its App Store page and screenshots, which show few of its features.
48. Eye Monitor can pause its reminders for a while, and Pro can repeat a reminder after an interval you set.

## Not included

These are apps you might expect here, and why they aren't in the tables:

- **[Pomatez](https://github.com/zidoro/pomatez)** (4,933 ★) is a Pomodoro timer.
- **[Workrave](https://workrave.org/download/)** (1,863 ★) offers builds for Windows and Linux. Its port to macOS is still in development, and none of its GitHub releases has a macOS build.
- **[Safe Eyes](https://github.com/slgobinath/safeeyes)** (1,788 ★) runs on Linux only.
- **[ProjectEye](https://github.com/noberumotto/ProjectEye)** (1,258 ★) runs on Windows only.
- **[EyesGuard](https://github.com/avestura/EyesGuard)** (580 ★) runs on Windows only.
- **[Shui](https://github.com/rock-zhang/Shui)** (378 ★) reminds you to drink water.
- **[Wind Down](https://github.com/schneefux/vscode-winddown)** (323 ★) is a VS Code extension.
- **[ianny](https://github.com/zefr0x/ianny)** (222 ★) runs on Linux with Wayland only.
- **[Strict Workflow](https://github.com/matchu/Strict-Workflow)** (196 ★) is a Chrome extension.
- **[Desk Tidy Sticky](https://github.com/sqmw/desk_tidy_sticky)** (163 ★) is a sticky-notes app with a focus timer and break reminders.
- **[OpenCareEyes](https://github.com/Odyphus/OpenCareEyes)** (139 ★) runs on Windows only.
- **[suntreee/LookAway](https://github.com/suntreee/LookAway)** (133 ★), a small Swift app, has no license, so it isn't open source, and it shares its name with LookAway.
- **[Perch](https://github.com/mossfinch/perch)** (120 ★) is a companion for AI coding agents that suggests stretches while you wait for them.
- **[Stand Up Buddy](https://github.com/CureJe/sedentary-reminder)** (100 ★) has only a Windows build in its latest release, 1.3.1.
- **[Eye Care 20 20 20](https://apps.apple.com/us/app/eye-care-20-20-20/id967901219)** is an iPhone and iPad app. The App Store lets it run on Macs with Apple silicon and macOS 12 or later, but marks it "Designed for iPad. Not verified for macOS."
- **[Stand Up! The Work Break Timer](https://apps.apple.com/us/app/stand-up-the-work-break-timer/id828244687)** is an iPhone and iPad app with no Mac version, last updated in March 2018.
- **[BreakTime](https://apps.apple.com/us/app/breaktime/id427475982)** by Excited Pixel is on the Mac App Store, but not among its results for "break reminder", and it isn't on GitHub. It was last updated in October 2015, to version 2.5.2, and still sells for $4.99.
- **[Move!](https://christiantietze.de/move-work-break/)** by Christian Tietze is sold on its developer's site, not on the Mac App Store or GitHub. Its [latest version](https://christiantietze.de/move-work-break/release-notes/), 1.4.5, is from 27 September 2019.
- **[Pandan](https://sindresorhus.com/pandan)** by Sindre Sorhus shows how long you've been using the Mac. Its App Store page calls it "a time awareness tool, not a traditional time tracker or break reminder". It can remind you at an interval you choose, but has no breaks of its own.
- **Breaks for Eyes** is now Intermission, which is in the tables.

## How this was measured

Each RAM and CPU figure comes from a single 5-minute run on one Mac, so take differences of a few MB or a fraction of a percent as noise.

- **Mac:** MacBook Pro (MacBookPro18,3) with an Apple M1 Pro and 16 GB of memory, on macOS 27.2.1 and AC power.
- **Screen locked:** the Mac's screen was locked and nobody used it during every run, between 14:45 and 17:48 on 10 December 2026. So each app was in the state it's in while you're away from the Mac. The numbers while you work at the Mac may differ.
- **Copies:** each app came from its GitHub release or its developer's site. It ran from a folder of its own, not from `/Applications`, after a check of its signature with `codesign` and `spctl`. Apps sold only on the Mac App Store couldn't be installed, so they weren't measured.
- **Settings:** each app ran with its default settings, except as noted below. Every app but bradipo was started once for 60 seconds and stopped, to keep a first-run window out of the measurement, then started again with `open -g` for the measurement. bradipo has no first-run window, so it was started once per run, with the settings it already had on this Mac, which differ from the defaults only in not asking about Launch at Login.
- **Timing:** the measurement started 2 minutes after launch and lasted 300 or 301 seconds. For every run but bradipo's first, the windows on screen were listed at the start and end of the measurement, to check that no break was on screen. The later runs also recorded, through Accessibility, what the app's menu bar item said. With the screen locked, Accessibility didn't list Time Out's settings window, or a panel after a click on ZenBreak's menu bar item, so Time Out's settings window couldn't be closed and ZenBreak couldn't be switched on, although Accessibility did list the panel of the break that started in Time Out's fourth run.
- **RAM:** the `phys_footprint` from `footprint -f bytes --noCategories -p <pid>` at the end of the measurement, summed over every process whose executable is inside the app's bundle, such as Electron's helper processes, and over the WebKit processes (`com.apple.WebKit.*`) that macOS starts for the app. System services, such as the `SetStoreUpdateService` process that ran during Sane Break's run, aren't counted. Blink Eye and Health Reminder draw their windows with the system's WebKit, so their numbers include its processes, which ran even with no window open. Time Out uses WebKit for its breaks, so its WebKit processes ran only in the run in which a break started. The other apps don't use WebKit, except for the update window of Sparkle in LookAway and Repose, which didn't open. The footprint is the memory a process has written to, including compressed memory, and leaves out the system libraries it shares with other apps.
- **CPU:** the user and system CPU time of the same processes from `ps -o time=` at the start and end of the measurement. The tables give the difference divided by the time between the two readings: 1 % is one CPU core busy for 3 seconds of 300.
- **One at a time:** each app was stopped with `kill` before the next one started.

| Run | Processes | RAM at the end | CPU time | Elapsed | Average CPU | Used in the first table |
| --- | --- | --- | --- | --- | --- | --- |
| bradipo | 1 | 16.0 MB | <0.01 s | 300 s | <0.01 % | ✅ |
| Stretchly | 4 | 102.4 MB | 1.31 s | 300 s | 0.44 % | ✅ |
| BreakTimer | 4 | 107.2 MB | 1.20 s | 300 s | 0.40 % | ✅ |
| PawPal | 4 | 105.1 MB | 38.92 s | 300 s | 12.97 % | ✅ |
| Health Reminder | 4 | 70.8 MB | 5.23 s | 300 s | 1.74 % | ✅ |
| Blink Eye | 4 | 120.6 MB | 0.68 s | 300 s | 0.23 % | ✅ |
| ZenBreak, switched off | 1 | 27.2 MB | 0.03 s | 300 s | 0.01 % | |
| Sane Break, past its welcome dialog | 1 | 26.1 MB | 4.03 s | 301 s | 1.34 % | ✅ |
| Repose | 1 | 18.4 MB | 5.75 s | 300 s | 1.92 % | ✅ |
| Kaskas | 1 | 18.5 MB | 1.80 s | 301 s | 0.60 % | ✅ |
| Time Out, with its settings window open | 1 | 44.4 MB | 10.30 s | 300 s | 3.43 % | ✅ |
| LookAway, with its trial ended | 2 | 39.0 MB | 1.12 s | 300 s | 0.37 % | |

MB is 1,000,000 bytes. `ps` gives CPU time in hundredths of a second, so <0.01 s means it didn't change.

Other runs:

- bradipo's first run, made without the window list, gave 16.1 MB and 0.01 %.
- ZenBreak's second run gave 27.1 MB and 0.01 %.
- Sane Break's first run, which stayed on its welcome dialog, gave 27.4 MB and <0.01 %.
- Time Out's first two runs gave 45.4 to 46.9 MB and 3.41 to 3.83 %, with its settings window open, and in the first run also Sparkle's question about updates. In its fourth run, a break had started by the end of the run, and with the break's own process and its WebKit processes, that run gave 108.1 MB and 4.37 %.
- LookAway's first run, which stayed on its onboarding window, gave 49.9 MB and 1.47 %.

Where an app didn't run as described above:

- **Stretchly and BreakTimer** show a welcome window or their settings at every launch until you click through them. On those launches, BreakTimer 2.0.3 also adds itself to your login items through System Events, which makes macOS ask whether it may control System Events. So their settings files were written before the first launch, with what clicking through sets: `"isFirstRun": false` for Stretchly and `"appInitialized": true` for BreakTimer.
- **Sane Break** shows a welcome dialog while its settings file is missing, and starts its timer only once you accept it. Its first run stayed on that dialog, so it was run again with its settings file written first, holding `shown-welcome=true`, which is what accepting the dialog sets.
- **ZenBreak** starts switched off, and does nothing until you turn it on. Its switch is in the panel that its menu bar item opens, which couldn't be reached with the screen locked, and ZenBreak keeps its settings where other apps can't write them. So both runs measured it switched off, and its numbers aren't in the first table.
- **Blink Eye** opens its dashboard at each launch unless it's started with `--minimized`, which is how its login item starts it, so it was started that way. Its onboarding wasn't completed, because the last step sends an install ID, the locale and the time zone to its developer. Its break timer runs without it.
- **Health Reminder** opens its main window at each launch unless it's started with `--silent`, which is how its login item starts it, so it was started that way.
- **Time Out** opened its settings window at each launch, and the window stayed open through each measurement, so its numbers include it. Time Out saves `settingsWindowVisible` in its preferences, so for its fourth run that was set to false during the first launch, but the window opened again. Before the first launch of its third and fourth runs, Sparkle's question about checking for updates was answered by setting `SUEnableAutomaticChecks` to true, as if you had chosen to check automatically.
- **LookAway** showed its onboarding at both launches of its first run, so that run stayed on it. For its second run, `hasCompletedOnboarding` was set to true in its preferences before the first launch, which is what finishing the onboarding sets. It then skipped the onboarding, but it had been tried on this Mac before, on 30 November, so its 7-day trial had ended. One minute after its first launch, its menu bar item read "LookAway, stopped", and a window of 600 × 402 points stayed open through the measurement. So its numbers aren't in the first table.
- **Kaskas** added itself to the login items at its first launch, as its code does once by default. It was removed afterwards.
- None of the apps was given a privacy permission, such as Accessibility, Screen Recording, or access to the camera or microphone.

## Sources

Each app's version, date, size, minimum macOS and languages come from its release or its App Store listing, its features from the pages below, and for the open-source and source-available apps also from the code at the release's tag.

- **bradipo:** [repository](https://github.com/marcoieni/bradipo), [v0.1.5 release](https://github.com/marcoieni/bradipo/releases/tag/v0.1.5), [README](../README.md).
- **Stretchly:** [repository](https://github.com/hovancik/stretchly), [README at v1.22.1](https://github.com/hovancik/stretchly/blob/v1.22.1/README.md), [v1.22.1 release](https://github.com/hovancik/stretchly/releases/tag/v1.22.1), [site](https://hovancik.net/stretchly), [Homebrew cask](https://formulae.brew.sh/cask/stretchly).
- **BreakTimer:** [repository](https://github.com/tom-james-watson/breaktimer-app), [v2.0.3 release](https://github.com/tom-james-watson/breaktimer-app/releases/tag/v2.0.3), [site](https://breaktimer.app), [Homebrew cask](https://formulae.brew.sh/cask/breaktimer).
- **PawPal:** [repository](https://github.com/zebangeth/PawPal), [asset license at v0.3.1](https://github.com/zebangeth/PawPal/blob/v0.3.1/ASSET_LICENSE.md), [v0.3.1 release](https://github.com/zebangeth/PawPal/releases/tag/v0.3.1).
- **Health Reminder:** [repository](https://github.com/kaima2022/Health-reminder), [README in English](https://github.com/kaima2022/Health-reminder/blob/v1.9.2/README.en.md), [v1.9.2 release](https://github.com/kaima2022/Health-reminder/releases/tag/v1.9.2).
- **Blink Eye:** [repository](https://github.com/nomandhoni-cs/blink-eye), [license](https://github.com/nomandhoni-cs/blink-eye/blob/v2.9.3/LICENSE), [v2.9.3 release](https://github.com/nomandhoni-cs/blink-eye/releases/tag/v2.9.3), [site](https://blinkeye.app), [pricing](https://blinkeye.app/en/pricing), [sale](https://api.blinkeye.app/discount).
- **ZenBreak:** [repository](https://github.com/Giuliopime/ZenBreak), [1.0.3 release](https://github.com/Giuliopime/ZenBreak/releases/tag/1.0.3), [site](https://zenbreak.app), [App Store](https://apps.apple.com/us/app/zenbreak-focus-timer/id6470151195).
- **Sane Break:** [repository](https://github.com/AllanChain/sane-break), [README at v0.10.7](https://github.com/AllanChain/sane-break/blob/v0.10.7/README.md), [v0.10.7 release](https://github.com/AllanChain/sane-break/releases/tag/v0.10.7), [documentation](https://allanchain.github.io/sane-break/), [App Store](https://apps.apple.com/us/app/sane-break/id6740942634).
- **Repose:** [repository](https://github.com/fikrikarim/repose), [v1.1.1 release](https://github.com/fikrikarim/repose/releases/tag/v1.1.1).
- **Kaskas:** [repository](https://github.com/ramazanberkozbek/kaskas), [v0.4.0 release](https://github.com/ramazanberkozbek/kaskas/releases/tag/v0.4.0).
- **Time Out:** [site](https://dejal.com/timeout/), [features](https://dejal.com/timeout/features/), [help](https://dejal.com/help/timeout/en/general.html), [actions](https://dejal.com/help/timeout/en/actions.html), [stand-up reminder](https://dejal.com/blog/how-can-i-add-a-reminder-to-stand-up-and-sit-down-without-stopping-working/), [release notes](https://dejal.com/timeout/release/), [App Store](https://apps.apple.com/us/app/time-out-break-reminders/id402592703), [Homebrew cask](https://formulae.brew.sh/cask/time-out).
- **LookAway:** [site](https://lookaway.com), [pricing](https://lookaway.com/pricing/), [refund policy](https://lookaway.com/refund-policy), [documentation](https://lookaway.com/docs/introduction), [changelog](https://lookaway.com/changelog/), [releases](https://github.com/mysticalbits/lookaway-releases/releases/tag/2.5.2), [App Store](https://apps.apple.com/us/app/lookaway-break-reminder/id6747192301), [Homebrew cask](https://formulae.brew.sh/cask/lookaway).
- **Take a break:** [App Store](https://apps.apple.com/us/app/take-a-break-timer-reminder/id1457158844?platform=mac).
- **Morph Rest:** [App Store](https://apps.apple.com/us/app/morph-rest-break-reminder/id6474056217?platform=mac).
- **Eye Monitor:** [site](https://eyemonitor.app), [reminder styles](https://eyemonitor.app/docs/reminder-styles/), [App Store, Mac](https://apps.apple.com/us/app/eye-monitor-break-reminders/id1527031341?platform=mac).
- **Intermission:** [site](https://tryintermission.com), [FAQ](https://tryintermission.com/faq.html), [App Store](https://apps.apple.com/us/app/intermission-breaks-for-eyes/id1439431081).
- **DeskRest:** [site](https://deskrest.com), [pricing](https://deskrest.com/pricing/), [FAQ](https://deskrest.com/faq/), [v1.9.0 release](https://github.com/Marceeelll/DeskRest-releases/releases/tag/v1.9.0), [v1.22.0 release](https://github.com/Marceeelll/DeskRest-releases/releases/tag/v1.22.0), [App Store](https://apps.apple.com/us/app/id6751417411?platform=mac), [LookAway's comparison](https://lookaway.com/compare/lookaway-vs-deskrest/), [Eye Monitor's comparison](https://eyemonitor.app/compare/deskrest/).
- **Pause:** [site](https://harshil.net/pause), [introduction](https://harshil.net/blog/introducing-pause/), [App Store](https://apps.apple.com/us/app/pause-take-a-break/id1599313358).
- **App Store data:** the [iTunes Lookup API](https://itunes.apple.com/lookup?id=402592703,6747192301,1457158844,6474056217,1439431081,6751417411,1599313358,6740942634,6470151195&country=us&entity=macSoftware) for versions, dates, sizes, minimum macOS and languages, and the App Store pages for in-app purchases. For Eye Monitor, whose Mac and iPhone apps share one listing and for which the API returns only the iPhone app, these come from its Mac page.
- **Choosing the apps:** the [GitHub repository search](https://github.com/search?q=break+reminder&type=repositories&s=stars&o=desc), GitHub topics such as [`break-reminder`](https://github.com/topics/break-reminder), and the [iTunes Search API](https://itunes.apple.com/search?term=break%20reminder&entity=macSoftware&country=us).
