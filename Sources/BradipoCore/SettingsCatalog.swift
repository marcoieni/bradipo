import Foundation

/// A section of the settings window, in sidebar order.
public enum SettingsSection: CaseIterable, Hashable, Sendable {
    case rhythm, workingHours, breakScreen, sounds, automation, meetings, apps, history, general

    /// The section's name in the language of `locale`, in the sidebar and above its form.
    public func title(in locale: Locale = .interface) -> String {
        let title: String.LocalizationValue = switch self {
        case .rhythm: "Rhythm"
        case .workingHours: "Working Hours"
        case .breakScreen: "Break Screen"
        case .sounds: "Sounds"
        case .automation: "Automation"
        case .meetings: "Meetings"
        case .apps: "Apps"
        case .history: "History"
        case .general: "General"
        }
        return String(bradipo: title, locale: locale)
    }

    /// The section's settings in the order shown. Each inner array is one box of the form.
    public var groups: [[Setting]] {
        switch self {
        case .rhythm:
            [[.workInterval, .shortBreakLength], [.longBreaks, .longBreakLength, .longBreakFrequency],
             [.breakWarning],
             [.strictBreaks],
             [.snoozeLength]]
        case .workingHours: [[.workingHoursOnly], [.workingHours]]
        // The preview comes first, as it shows what the settings below it do.
        case .breakScreen:
            [[.previewBreak], [.showBanner, .bannerPlacement], [.shortBreakPhrases, .longBreakPhrases],
             [.accentColor, .glowIntensity], [.screenSharing]]
        case .sounds: [[.startSound, .endSound]]
        case .automation: [[.startScript, .endScript], [.startShortcut, .endShortcut]]
        case .meetings: [[.deferDuringMeetings, .cameraHoldsBreaks, .meetingGracePeriod], [.ignoredApps]]
        // The list shows every open app, so it comes last, where it can't push other controls out of view.
        case .apps: [[.deferInFullScreen, .appGracePeriod], [.holdWhileAppsAreOpen, .appsHoldingBreaks]]
        case .history: [[.keepHistory], [.recentDays], [.clearHistory]]
        // The menu bar's moments share a box, as choosing what one shows can change the others.
        case .general:
            [[.launchAtLogin], [.menuBarWhileWorking, .menuBarNearBreak, .menuBarDuringBreak],
             [.version, .updates, .sourceCode], [.restoreDefaults]]
        }
    }
}

/// A row of the settings window. The window takes each row's words and its place from here.
public enum Setting: CaseIterable, Hashable, Sendable {
    case workInterval, shortBreakLength, longBreaks, longBreakLength, longBreakFrequency, snoozeLength
    case breakWarning
    case strictBreaks
    case workingHoursOnly, workingHours
    case previewBreak, showBanner, bannerPlacement, shortBreakPhrases, longBreakPhrases, accentColor, glowIntensity
    case screenSharing
    case startSound, endSound
    case startScript, endScript, startShortcut, endShortcut
    case deferDuringMeetings, cameraHoldsBreaks, meetingGracePeriod, ignoredApps
    case deferInFullScreen, appGracePeriod, holdWhileAppsAreOpen, appsHoldingBreaks
    case keepHistory, recentDays, clearHistory
    case launchAtLogin, menuBarWhileWorking, menuBarNearBreak, menuBarDuringBreak, version, updates, sourceCode
    case restoreDefaults

    /// The setting's name in the language of `locale`, beside its control and in the sidebar's search results.
    public func title(in locale: Locale = .interface) -> String {
        let title: String.LocalizationValue = switch self {
        case .workInterval: "Work interval"
        case .shortBreakLength: "Short break length"
        case .longBreaks: "Long breaks"
        case .longBreakLength: "Long break length"
        case .longBreakFrequency: "Short breaks before a long break"
        case .breakWarning: "Warn before a break"
        case .strictBreaks: "Strict breaks"
        case .snoozeLength: "Snooze length"
        case .workingHoursOnly: "Remind only during working hours"
        case .workingHours: "Days and hours"
        case .previewBreak: "Preview a break"
        case .showBanner: "Show the break banner"
        case .bannerPlacement: "Banner size and position"
        case .shortBreakPhrases: "Short break phrases"
        case .longBreakPhrases: "Long break phrases"
        case .accentColor: "Accent color"
        case .glowIntensity: "Border glow intensity"
        case .screenSharing: "Show breaks in screen sharing"
        case .startSound: "Play a sound when a break starts"
        case .endSound: "Play a sound when a break ends"
        case .startScript: "Run a script when a break starts"
        case .endScript: "Run a script when a break ends"
        case .startShortcut: "Run a shortcut when a break starts"
        case .endShortcut: "Run a shortcut when a break ends"
        case .deferDuringMeetings: "Defer breaks during meetings"
        case .cameraHoldsBreaks: "Camera holds breaks"
        case .meetingGracePeriod: "Grace period after a meeting"
        case .ignoredApps: "Ignored apps"
        case .deferInFullScreen: "Defer breaks in full screen"
        case .appGracePeriod: "Grace period after an app"
        case .holdWhileAppsAreOpen: "Hold breaks while chosen apps are open"
        case .appsHoldingBreaks: "Apps that hold breaks"
        case .keepHistory: "Keep a history of breaks"
        // As many days as `BreakHistory.dayCount`.
        case .recentDays: "The last 7 days"
        case .clearHistory: "Clear all history"
        case .launchAtLogin: "Launch at login"
        case .menuBarWhileWorking: "Menu bar while working"
        case .menuBarNearBreak: "Menu bar in the minute before a break"
        case .menuBarDuringBreak: "Menu bar during a break"
        case .version: "Version"
        case .updates: "Updates"
        case .sourceCode: "Source code"
        case .restoreDefaults: "Reset all settings"
        }
        return String(bradipo: title, locale: locale)
    }

    /// The section whose form shows the setting.
    public var section: SettingsSection {
        // `everySettingHasOnePlaceInTheWindow` checks that there's one.
        SettingsSection.allCases.first { $0.groups.joined().contains(self) }!
    }

    /// Words besides the title that find the setting in a search: what its control says, what the menu called it
    /// before the settings moved to a window, and related terms such as Desk View. They're in the language of
    /// `locale`, which is the one the window shows and someone searches in.
    public func keywords(in locale: Locale = .interface) -> [String] {
        let keywords: [String.LocalizationValue] = switch self {
        // Custom as for the other lengths, and what someone who wants breaks more or less often calls the time from one
        // break to the next. A keyword matches anywhere in it, so none says "long" or "length", which would list the
        // work interval for "long break frequency" or "break length". "Break frequency" is a whole keyword here and
        // only part of one of the long breaks' frequency, so a search for it opens the work interval first. Where the
        // singular for a break isn't inside the plural, as Italian "pausa" isn't in "pause", one of them has the
        // singular, so that a search with it doesn't find only the long breaks' frequency.
        case .workInterval: ["Custom", "Break interval", "Break frequency", "Time between breaks", "How often"]
        // Custom, and what someone who wants longer or shorter breaks calls how long one lasts. The work interval's
        // "Time between breaks" has both words of "Break time", but only the lengths have it as a whole keyword, so a
        // search for it opens them first.
        case .shortBreakLength, .longBreakLength: ["Custom", "Break time", "Break duration"]
        case .longBreakFrequency: ["Long break after", "Long break frequency"]
        // What other apps call it, and Custom as for the other lengths. No "Countdown", which finds the menu bar's.
        case .breakWarning: ["Advance warning", "Notification", "Custom"]
        // What other apps call it, and what it keeps someone from doing.
        case .strictBreaks: ["Strict mode", "Skip"]
        // No "Duration": as a whole keyword, it would open ahead of the breaks' lengths, which it more likely means.
        case .snoozeLength: ["Postpone", "Delay", "Later", "Custom"]
        case .workingHoursOnly: ["Schedule"]
        // The rows are named after the days, each with its blocks of hours, and the days without any say Day off,
        // unless the hours of the day before run into them.
        case .workingHours: ["Schedule", "Blocks", "Start", "End", "Time", "Weekdays", "Weekends", "Day off"]
        // What the button says, also while it ends a preview, and what else someone who wants to see a break might
        // call it.
        case .previewBreak: ["Preview", "End Preview", "Test", "Try", "Demo"]
        case .bannerPlacement: ["Reset on All Displays"]
        // Other words for the phrases, and what the button says.
        case .shortBreakPhrases, .longBreakPhrases:
            ["Banner text", "Message", "Suggestions", "Ideas", "Exercises", "Restore Default"]
        case .accentColor: ["Restore Default", "Default color"]
        // What someone whose screenshots or recordings lack the breaks looks for. A keyword matches anywhere in it, but
        // in many languages the singular isn't inside the plural, as Italian "registrazione" isn't in "registrazioni",
        // so each has a keyword. A plural is the whole word, as Danish "skærmoptagelser" rather than "optagelser", and
        // one that contains its singular, as German "Screenshots", can stand for both.
        case .screenSharing: ["Screenshot", "Screenshots", "Recording", "Recordings", "Capture"]
        case .startSound: ["Play Sound When Breaks Start"]
        case .endSound: ["Play Sound When Breaks End"]
        // What the button says, and other words for a script and for what it's for.
        case .startScript, .endScript: ["Choose…", "Choose", "Shell", "Command", "Program", "Executable", "Hook"]
        // The app that the shortcuts come from, what it was called before, and the app it took over from. A keyword
        // matches anywhere in it, so none holds a common word: "Workflow", the app's first name, would list the
        // shortcuts for "work", and "Shortcuts app" for "app".
        case .startShortcut, .endShortcut: ["Shortcuts", "Siri Shortcuts", "Automator"]
        case .deferDuringMeetings: ["Microphone", "Camera"]
        // What keeps the camera on all day, another name for the camera, and what turning the switch off leaves.
        case .cameraHoldsBreaks: ["Desk View", "Virtual camera", "Webcam", "Microphone only"]
        // What ignoring covers, and what the button says.
        case .ignoredApps: ["Microphone", "Add App…"]
        case .deferInFullScreen: ["Fullscreen"]
        // What the break does once the hold ends, and Custom as for the other lengths. Each title says what held the
        // break, so "meeting delay" and "app delay" each find their own.
        case .meetingGracePeriod, .appGracePeriod: ["Delay", "Wait", "Custom"]
        // Where a chosen app holds breaks too with the switch on.
        case .holdWhileAppsAreOpen: ["Background"]
        // What such an app is likely to be, where it holds breaks, and what the button says.
        case .appsHoldingBreaks: ["Games", "In front", "Add App…"]
        // What else someone might call a list of their breaks by day.
        case .recentDays: ["Statistics", "Stats", "Log"]
        case .clearHistory: ["Clear History"]
        // What the rows' pictures show without naming it, and what someone after the sloth in place of the countdown
        // might look for.
        case .menuBarWhileWorking, .menuBarNearBreak, .menuBarDuringBreak: ["Sloth", "Countdown", "Icon", "Hide"]
        case .version: ["About bradipo"]
        case .updates: ["Check for Updates…"]
        case .sourceCode: ["About bradipo", "GitHub", "Commit"]
        case .restoreDefaults: ["Restore Defaults"]
        default: []
        }
        // The days that the rows of hours are named after, which have their own words in the language of `locale`.
        let names = self == .workingHours ? Calendar.current.weekdayNames(in: locale) : []
        // Keep a button in the results as someone types its ellipsis one period at a time.
        return keywords.flatMap { key in
            let label = String(bradipo: key, locale: locale)
            return label.contains("…") ? [label, label.replacingOccurrences(of: "…", with: "...")] : [label]
        } + names
    }

    /// Shown under the title where the title alone doesn't say what the setting does, in the language of `locale`.
    public func detail(in locale: Locale = .interface) -> String? {
        let detail: String.LocalizationValue? = switch self {
        case .longBreaks: "Turn off to take only short breaks."
        case .breakWarning: "Shows a small notice on every display. Your clicks go through it."
        case .strictBreaks: "You can't stop, snooze or shorten a break once it starts."
        // The break that comes back counts toward the long break as any other does. A snooze can last less than the
        // length set, which `delayNote` adds.
        case .snoozeLength:
            "A snoozed break doesn't count toward the long break. A break of the same kind comes back after this long."
        case .workingHoursOnly: "Outside them, no break comes due, and the countdown waits at its full length."
        // The preview is a short break, as most are. Nothing but the screen knows of it.
        case .previewBreak: "Shows the border glow and the banner as a short break would. It doesn't count as a break."
        case .showBanner: "Without it, a break shows only the border glow."
        // A preview's banner is the one to drag without waiting for a break.
        case .bannerPlacement:
            "Drag the banner during a break or a preview to move or resize it. Make it larger to keep its buttons in view."
        case .shortBreakPhrases: "One per line. Each short break shows one of them at random in the banner."
        case .longBreakPhrases: "One per line. Each long break shows one of them at random in the banner."
        case .accentColor: "Colors the border glow and the banner."
        case .glowIntensity: "Adjust the intensity to preview the glow on every display. At 0% the border disappears."
        case .screenSharing: "Also in recordings and screenshots. Some capture apps might show breaks anyway."
        case .startSound: "Not when you start the break yourself."
        case .endSound: "Only after a break that runs its full length."
        // A shortcut runs for the same breaks as a script.
        case .startScript, .startShortcut: "Also when you start the break yourself."
        // Pausing reminders during a break snoozes it first, so "snooze" covers that too.
        case .endScript, .endShortcut: "Also when you stop or snooze the break, or time away ends it."
        case .deferDuringMeetings: "A break that comes due waits while another app uses the microphone."
        case .cameraHoldsBreaks: "Turn off if a virtual camera or Desk View keeps the camera on all day."
        case .meetingGracePeriod: "Once a meeting stops holding a break, the break waits before it starts."
        case .ignoredApps: "An ignored app can use the microphone without holding breaks. Ignoring doesn't cover the camera."
        case .deferInFullScreen: "A break that comes due waits while the app in front fills a screen."
        case .appGracePeriod: "Once an app stops holding a break, the break waits before it starts."
        // The list of the apps is right below the switch.
        case .holdWhileAppsAreOpen: "A chosen app holds breaks in the background too. Quitting it lets the break start."
        case .appsHoldingBreaks: "A break that comes due waits while one of them is in front."
        case .keepHistory: "Kept only on this Mac."
        // Under the first of the menu bar's moments, as it speaks of the rows below, to say why choosing what one of
        // them shows can change the others.
        case .menuBarWhileWorking: "Selecting the countdown in one row also selects it in the rows below."
        case .updates: "bradipo never checks on its own."
        default: nil
        }
        return detail.map { String(bradipo: $0, locale: locale) }
    }

    /// The longest a snooze or grace period lasts when the work interval cuts it short. The pop-up still shows
    /// the saved length, which applies again once the work interval is long enough.
    /// Returns nil for other settings or when the full length fits in the work interval.
    public func delayNote(for duration: TimeInterval, workDuration: TimeInterval,
                          in locale: Locale = .interface) -> String? {
        let length = BreakTimer.cappedDelay(duration, workDuration: workDuration)
        guard length < duration else { return nil }
        let longest = DurationDraft.title(Int(length), in: locale)
        return switch self {
        case .snoozeLength:
            String(bradipo: "The work interval is shorter, so a snooze lasts at most \(longest).", locale: locale)
        case .meetingGracePeriod, .appGracePeriod:
            String(bradipo: "The work interval is shorter, so the grace period lasts at most \(longest).", locale: locale)
        default: nil
        }
    }

    /// What the banner's row says in place of its detail, in the language of `locale`, while the border glow's
    /// `glowIntensity`, from 0 to 1, is 0: that without the banner a break shows nothing, rather than only the glow as
    /// the detail says. Nil while there's a glow, even one the slider rounds to 0%, since the overlay draws any glow
    /// above 0.
    public static func showBannerDetail(glowIntensity: Double, in locale: Locale = .interface) -> String? {
        guard glowIntensity == 0 else { return nil }
        return String(bradipo: "The border glow is at 0%, so without the banner a break shows nothing.",
                      locale: locale)
    }

    /// What the row of the apps that hold breaks says in place of its detail, in the language of `locale`, while they
    /// hold breaks for as long as they're open, rather than only in front as the detail says.
    public static func appsHoldingBreaksWhileOpenDetail(in locale: Locale = .interface) -> String {
        String(bradipo: "A break that comes due waits while one of them is open.", locale: locale)
    }

    /// What the row of the long breaks' phrases says in place of its detail, in the language of `locale`, while long
    /// breaks are off, which greys the list out: where to turn them on. Every other row that greys out sits under the
    /// switch it waits for, but the long breaks' is in another section, out of sight.
    public static func longBreakPhrasesOffDetail(in locale: Locale = .interface) -> String {
        let setting = Setting.longBreaks.title(in: locale)
        let section = Setting.longBreaks.section.title(in: locale)
        return String(bradipo: "Turn on \(setting) in \(section) to edit them.", locale: locale)
    }

    /// What Restore Defaults says it does, in the language of `locale`: whether it clears the schedules, break phrases
    /// or automation choices saved, turns the history on again, and turns off Launch at login. The alert says only
    /// what restoring changes, so with none of the three, this is empty and the alert's title stands alone. Each
    /// sentence has a line of its own, so that no space comes between them in a language that doesn't put one there,
    /// such as Japanese.
    public static func restoreDefaultsMessage(clearsSettings: Bool = false, turnsOnHistory: Bool = false,
                                              turnsOffLaunchAtLogin: Bool = false,
                                              in locale: Locale = .interface) -> String {
        let settings = String(bradipo: "Your custom schedules, break phrases, and automation choices will be cleared.",
                              locale: locale)
        let history = String(bradipo: "The history will be turned on again.", locale: locale)
        let login = String(bradipo: "Launch at login will be turned off.", locale: locale)
        return [clearsSettings ? settings : nil, turnsOnHistory ? history : nil, turnsOffLaunchAtLogin ? login : nil]
            .compactMap(\.self).joined(separator: "\n")
    }

    /// More than the detail has room for, in the language of `locale`, which the button after the title shows: what
    /// someone needs to know to use the setting and can't find out by trying it, such as what a script is told. Few
    /// settings have any. It's inline Markdown, whose backticks mark code, such as the name of an environment variable.
    public func info(in locale: Locale = .interface) -> String? {
        let info: String.LocalizationValue? = switch self {
        case .longBreakLength:
            """
            If the long break is next and you're away from the Mac for at least this long, the time away counts as \
            the long break and a new cycle starts. You're away while the screen is locked, the screen saver is on, \
            the Mac or its display is asleep, or the Mac is switched to another user.
            """
        case .strictBreaks:
            """
            In an emergency, lock the screen: time away always ends a break. Breaks that you start yourself are strict \
            too. If you change this during a break, it applies from the next one.
            """
        case .startScript, .endScript:
            """
            The file must be executable, and a script must start with a line that names its interpreter, such as \
            `#!/bin/sh`. It gets two environment variables: `BRADIPO_EVENT` is `break-start` or `break-end`, and \
            `BRADIPO_BREAK` is `short` or `long`.
            """
        case .startShortcut, .endShortcut:
            """
            The shortcut gets a dictionary as its input: `event` is `break-start` or `break-end`, and `break` is \
            `short` or `long`.
            """
        case .ignoredApps:
            """
            Some apps record through a shared macOS service, as Safari does through `com.apple.WebKit.GPU`. To \
            ignore one, turn on that service here while the app uses the microphone. That ignores every app that \
            records through the service.
            """
        // The grace period that follows a hold is the one after whatever held the break last.
        case .meetingGracePeriod:
            """
            If a meeting holds the break again during the grace period, the grace period starts over when the \
            meeting ends. If an app is the last to hold the break, the grace period after an app applies instead.
            """
        // A sample that finds both a call and an app in front holding the break reports the app first.
        case .appGracePeriod:
            """
            If an app holds the break again during the grace period, the grace period starts over once the app stops \
            holding it. If a meeting is the last to hold the break, such as a call that's still on by then, the \
            grace period after a meeting applies instead.
            """
        case .appsHoldingBreaks:
            """
            Only an app with an icon in the Dock can be in front. An app without one, such as a menu bar app or \
            the Raycast launcher, holds breaks only if you add it here and turn on the switch above.
            """
        case .recentDays:
            """
            bradipo can't tell whether you rested, so the history says only how each break ended: it ran its full \
            length, you stopped or snoozed it, or time away, such as locking the screen, ended it. A snoozed break \
            comes back as a break of its own. When the long break is next, time away can count as it.
            """
        default: nil
        }
        return info.map { String(bradipo: $0, locale: locale) }
    }
}
