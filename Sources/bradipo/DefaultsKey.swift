import BradipoCore
import Foundation

/// The UserDefaults keys that the app and its settings window share.
enum DefaultsKey {
    static let workSeconds = "workSeconds"
    static let breakSeconds = "breakSeconds"
    static let longBreaksEnabled = "longBreaksEnabled"
    static let longBreakSeconds = "longBreakSeconds"
    static let shortBreaksBeforeLongBreak = "shortBreaksBeforeLongBreak"
    static let snoozeSeconds = "snoozeSeconds"
    /// How many seconds before a break its warning comes up. At 0, which Settings shows as Off, there's none.
    static let breakWarningSeconds = "breakWarningSeconds"
    static let strictBreaks = "strictBreaks"
    static let showBreakBanner = "showBreakBanner"
    /// The phrases the banner can show for a kind of break, as typed: one on each line. Until the list is edited,
    /// they're `BreakPhrases.initialText(for:)`. Saved empty, they leave the banner saying which kind of break it is.
    static let shortBreakPhrases = "shortBreakPhrases"
    static let longBreakPhrases = "longBreakPhrases"
    /// The raw value of `BreakAccent`.
    static let accentColor = "accentColor"
    /// How strong the border glow is, from 0 to 1.
    static let borderGlowIntensity = "borderGlowStrength"
    static let showBreaksInScreenSharing = "showBreaksInScreenSharing"
    static let breakStartSound = "breakStartSoundEnabled"
    static let breakEndSound = "breakEndSoundEnabled"
    /// A sound's file name, rather than the name Settings shows.
    static let breakStartSoundName = "breakStartSoundName"
    static let breakEndSoundName = "breakEndSoundName"
    /// The path of the file that runs as a break starts or ends. Empty or absent until one is chosen, which runs
    /// nothing.
    static let breakStartScript = "breakStartScript"
    static let breakEndScript = "breakEndScript"
    /// The identifier of the shortcut that runs as a break starts or ends. Empty or absent until one is chosen, which
    /// runs nothing.
    static let breakStartShortcut = "breakStartShortcut"
    static let breakEndShortcut = "breakEndShortcut"
    /// The chosen shortcut's name when Settings last listed it, which names the shortcut once it's deleted.
    static let breakStartShortcutName = "breakStartShortcutName"
    static let breakEndShortcutName = "breakEndShortcutName"
    static let deferBreaksDuringMeetings = "pauseDuringMeetings"
    static let cameraHoldsBreaks = "cameraHoldsBreaks"
    static let ignoredMeetingApps = "ignoredMeetingApps"
    /// How many seconds a break that a meeting held waits once nothing holds it. At 0, which Settings shows as Off, it
    /// starts then.
    static let meetingGracePeriodSeconds = "meetingGracePeriodSeconds"
    static let deferBreaksInFullScreen = "deferBreaksInFullScreen"
    /// As `meetingGracePeriodSeconds`, for a break that an app held.
    static let appGracePeriodSeconds = "appGracePeriodSeconds"
    /// The apps that hold a due break while they're in front, as names by identifier.
    static let appsHoldingBreaks = "appsHoldingBreaks"
    /// Whether those apps hold it for as long as they're open, in front or not.
    static let holdBreaksWhileAppsAreOpen = "holdBreaksWhileAppsAreOpen"
    static let workingHoursOnly = "workingHoursOnly"
    /// The raw value of `WorkingHours`.
    static let workingHours = "workingHours"
    /// The `Date` at which a timed pause ends. Absent while there's none, as it is while reminders are paused
    /// indefinitely, which a relaunch resumes.
    static let pauseEnd = "pauseEnd"
    /// The raw value of `MenuBarCountdown`.
    static let menuBarCountdown = "menuBarCountdown"
    /// Whether breaks are added to the history. Turning it off keeps the breaks already there, until they're older
    /// than the days that Settings lists or Clear History removes them.
    static let keepBreakHistory = "keepBreakHistory"
    /// The break history, as `BreakHistory.savedData`. It isn't a setting, so restoring settings keeps it, and it
    /// doesn't count as a change that there is to restore.
    static let breakHistory = "breakHistory"
    /// Whether bradipo still asks to open at login, which the first launch of a version that asks decides and saves
    /// (see `FirstLaunch.loginQuestion`). It isn't a setting either, so Restore Defaults keeps it: the person who
    /// restores is in Settings, by the Launch at login switch that the reset turns off.
    static let asksToLaunchAtLogin = "asksToLaunchAtLogin"

    /// The preferences shown in Settings and their values on a fresh install.
    /// The pause deadline is timer state and survives restoring settings, and so do the break history and whether
    /// bradipo still asks to open at login. So does the frame AppKit saves for the Settings window, with the autosave
    /// name `SettingsWindow.frameName`: it isn't a setting, and resetting it would move the window that Restore
    /// Defaults is clicked in.
    @MainActor private static let settings: [String: Any] = [
        workSeconds: Int(BreakTimer.defaultWorkDuration), breakSeconds: Int(BreakTimer.defaultShortBreakDuration),
        longBreaksEnabled: true, longBreakSeconds: Int(BreakTimer.defaultLongBreakDuration),
        shortBreaksBeforeLongBreak: BreakTimer.defaultShortBreaksBeforeLongBreak,
        snoozeSeconds: Int(BreakTimer.defaultSnoozeDuration),
        breakWarningSeconds: 0,
        strictBreaks: false,
        workingHoursOnly: false, workingHours: WorkingHours.default.rawValue,
        showBreakBanner: true,
        // Registered rather than saved so unedited phrases follow the app's language on its next launch.
        shortBreakPhrases: BreakPhrases.initialText(for: .short), longBreakPhrases: BreakPhrases.initialText(for: .long),
        accentColor: BreakAccent.mistBlue.rawValue, borderGlowIntensity: BorderGlowIntensity.defaultValue,
        showBreaksInScreenSharing: false,
        breakStartSound: false, breakEndSound: false,
        breakStartSoundName: AlertSound.breakStartDefault, breakEndSoundName: AlertSound.breakEndDefault,
        breakStartScript: "", breakEndScript: "", breakStartShortcut: "", breakEndShortcut: "",
        breakStartShortcutName: "", breakEndShortcutName: "",
        deferBreaksDuringMeetings: true, cameraHoldsBreaks: true, ignoredMeetingApps: [:], appsHoldingBreaks: [:],
        meetingGracePeriodSeconds: 0, deferBreaksInFullScreen: false, appGracePeriodSeconds: 0,
        holdBreaksWhileAppsAreOpen: false,
        menuBarCountdown: MenuBarCountdown.default.rawValue,
        keepBreakHistory: true,
    ]

    @MainActor static func registerSettings(in defaults: UserDefaults,
                                            domain: String = kCFPreferencesCurrentApplication as String) {
        defaults.register(defaults: settings)
        // Earlier versions saved the phrases typed back to the original ones, which kept them in that language.
        for kind in [BreakKind.short, .long] { forgetDefaultPhrases(for: kind, in: defaults, domain: domain) }
    }

    /// Whether the keys saved before a launch show that bradipo ran on this Mac before, which takes one of its own: a
    /// setting, a pause, the break history, where a banner was dragged on a display, or the Settings window's frame.
    /// macOS can save others for an app that has never run, such as a language chosen for it alone in System Settings,
    /// or a keyboard shortcut for one of its menu items (`NSUserKeyEquivalents`).
    @MainActor static func showEarlierUse(savedKeys: some Sequence<String>) -> Bool {
        savedKeys.contains { key in
            settings[key] != nil || [pauseEnd, breakHistory, "NSWindow Frame \(SettingsWindow.frameName)"].contains(key)
                // v0.1.0 to v0.1.2 saved a banner's placement under an older name.
                || [BreakCardPlacement.keyPrefix, "breakCardPosition."].contains { key.hasPrefix($0) }
        }
    }

    /// Saves that bradipo no longer asks to open at login, as the question shows: it asks once.
    static func stopAskingToLaunchAtLogin(in defaults: UserDefaults) {
        defaults.set(false, forKey: asksToLaunchAtLogin)
    }

    /// The keys of the settings that restoring changes, and of the banner placements saved. Any of them enables
    /// Restore Defaults.
    @MainActor static func customSettings(in defaults: UserDefaults = .standard,
                                          domain: String = kCFPreferencesCurrentApplication as String) -> Set<String> {
        // Restore only removes values saved by this app. Launch arguments and other domains survive it.
        let saved = defaults.persistentDomain(forName: domain) ?? [:]
        return Set(saved.filter { key, stored in
            guard let initial = settings[key] else {
                return BreakCardPlacement.isSavedPlacement(key: key, value: stored)
            }
            guard !(stored as AnyObject).isEqual(initial),
                  (stored as AnyObject).isEqual(defaults.object(forKey: key)) else { return false }

            // Settings can show the same choice for different stored values, such as a week written with extra
            // whitespace or a sound name it doesn't recognize. Read these as the controls do.
            let value: Any = switch key {
            case workingHours: WorkingHours(rawValue: defaults.string(forKey: key) ?? "").rawValue
            case menuBarCountdown: MenuBarCountdown(saved: defaults.string(forKey: key)).rawValue
            case breakStartSoundName: BreakSound.start.fileName(saved: defaults.string(forKey: key))
            case breakEndSoundName: BreakSound.end.fileName(saved: defaults.string(forKey: key))
            case accentColor: BreakAccent(rawValue: defaults.integer(forKey: key)).rawValue
            case borderGlowIntensity: BorderGlowIntensity.savedValue(in: defaults)
            case ignoredMeetingApps, appsHoldingBreaks: defaults.appNames(forKey: key)
            // A cached shortcut name only labels a chosen identifier, which already counts as a change.
            case breakStartShortcutName, breakEndShortcutName: ""
            case workSeconds, breakSeconds, longBreakSeconds, snoozeSeconds:
                ScheduleLimits.seconds(defaults.integer(forKey: key))
            case meetingGracePeriodSeconds, appGracePeriodSeconds:
                ScheduleLimits.seconds(defaults.integer(forKey: key), canBeOff: true)
            case breakWarningSeconds: ScheduleLimits.seconds(defaults.integer(forKey: key), canBeOff: true)
            case shortBreaksBeforeLongBreak: ScheduleLimits.shortBreaks(defaults.integer(forKey: key))
            default:
                if initial is Bool { defaults.bool(forKey: key) } else { defaults.string(forKey: key) ?? "" }
            }
            return !(value as AnyObject).isEqual(initial)
        }.keys)
    }

    /// The settings that the alert's first sentence, "Your custom schedules, break phrases, and automation choices will
    /// be cleared.", doesn't name. It names every length or time (Rhythm, Working Hours, and the grace periods after a
    /// meeting and after an app), both lists of break phrases, and Automation's scripts and shortcuts. Whether meetings
    /// or the camera hold breaks, and which apps do or are ignored, are conditions rather than times, so it doesn't
    /// name them, nor whether breaks are strict, how they look and sound or the menu bar's countdown. After changes to
    /// these alone, the alert leaves the sentence out, as it would warn about choices that were never made, and its
    /// title still says that every setting is restored. Any setting not listed here counts, so one added later warns
    /// until it's listed: restoring can't be undone, and a warning too many does less harm than one missing.
    private static let settingsLeftOutOfRestoreMessage: Set<String> = [
        // How breaks look and sound, and the menu bar's countdown.
        showBreakBanner, accentColor, borderGlowIntensity, showBreaksInScreenSharing,
        breakStartSound, breakEndSound, breakStartSoundName, breakEndSoundName, menuBarCountdown,
        // What holds breaks, or doesn't: conditions, not times.
        deferBreaksDuringMeetings, cameraHoldsBreaks, deferBreaksInFullScreen, appsHoldingBreaks, ignoredMeetingApps,
        holdBreaksWhileAppsAreOpen,
        // Whether a break can be ended early: no time either.
        strictBreaks,
        // The history's switch, which has a sentence of its own.
        keepBreakHistory,
    ]

    /// What Restore Defaults says it does, given the `changedKeys` that `customSettings` lists and whether bradipo
    /// `launchesAtLogin`. Each sentence shows only while what it names changed, and the history's switch has a
    /// sentence of its own.
    static func restoreDefaultsMessage(changedKeys: Set<String>, launchesAtLogin: Bool,
                                       in locale: Locale = .interface) -> String {
        // A banner dragged on a display saves a key of its own, which the sentence doesn't name either.
        let clearsSettings = changedKeys.contains { key in
            !settingsLeftOutOfRestoreMessage.contains(key) && !key.hasPrefix(BreakCardPlacement.keyPrefix)
        }
        return Setting.restoreDefaultsMessage(clearsSettings: clearsSettings,
                                              turnsOnHistory: changedKeys.contains(keepBreakHistory),
                                              turnsOffLaunchAtLogin: launchesAtLogin, in: locale)
    }

    /// Removes every setting, so each falls back to its default. Restore Defaults can't be undone, and so nothing
    /// before it can be either: `undoManager` forgets all its steps. A step of a list's Restore Default would bring the
    /// list back after a reset the person confirmed, and a step of the editor's typing would apply to the text that
    /// replaced what was typed, and garble it.
    @MainActor static func restoreSettings(in defaults: UserDefaults, undoManager: UndoManager? = nil) {
        for key in settings.keys { defaults.removeObject(forKey: key) }
        undoManager?.removeAllActions()
    }

    /// Removes the phrases saved for a kind of break if they're the kind's phrases on a fresh install, in the app's
    /// language, which is what undoing an edit leaves. Saved, that text would stay in this language when the app's
    /// language changes, while General counts it as the default and offers nothing to restore. Removed, as Restore
    /// Defaults does, the list follows the app's language again. A list emptied on purpose stays saved as empty.
    @MainActor static func forgetDefaultPhrases(for kind: BreakKind, in defaults: UserDefaults = .standard,
                                                domain: String = kCFPreferencesCurrentApplication as String) {
        let key = kind.phrasesKey
        // Only the list saved by this app counts, which is the one removed. Phrases read instead of it, such as a
        // launch argument or a value saved for this Mac alone, can be the original ones while that list is custom.
        if defaults.persistentDomain(forName: domain)?[key] as? String == settings[key] as? String {
            defaults.removeObject(forKey: key)
        }
    }

    /// Whether a kind of break's phrases are a list that this app saved, which the list's Restore Default removes. It's
    /// a list that Restore Defaults counts as changed too, so the two buttons agree. A list read instead of it, such as
    /// a launch argument, is one that removing the saved list wouldn't change.
    @MainActor static func hasCustomPhrases(for kind: BreakKind, in defaults: UserDefaults = .standard,
                                            domain: String = kCFPreferencesCurrentApplication as String) -> Bool {
        customSettings(in: defaults, domain: domain).contains(kind.phrasesKey)
    }

    /// Removes the phrases saved for a kind of break, as Restore Defaults does, so the list is the kind's phrases on a
    /// fresh install again and follows the app's language as if it had never been edited. A long list typed by hand
    /// is easy to lose to a stray click, so `undoManager` can put it back.
    @MainActor static func restorePhrases(for kind: BreakKind, in defaults: UserDefaults = .standard,
                                          domain: String = kCFPreferencesCurrentApplication as String,
                                          undoManager: UndoManager?) {
        savePhrases(nil, for: kind, in: defaults, domain: domain, undoManager: undoManager)
    }

    /// Saves `text` as a kind of break's phrases, or removes them if it's nil, and registers the opposite with
    /// `undoManager`, which then registers this again for redo. The editor's own undo steps are for the text it showed
    /// before, so this one, on top of them, puts that text back before any of them applies to it.
    @MainActor private static func savePhrases(_ text: String?, for kind: BreakKind, in defaults: UserDefaults,
                                               domain: String, undoManager: UndoManager?) {
        let key = kind.phrasesKey
        let saved = defaults.persistentDomain(forName: domain)?[key] as? String
        if let text { defaults.set(text, forKey: key) } else { defaults.removeObject(forKey: key) }
        undoManager?.registerUndo(withTarget: defaults) { [weak undoManager] defaults in
            savePhrases(saved, for: kind, in: defaults, domain: domain, undoManager: undoManager)
        }
    }
}

extension UserDefaults {
    /// The apps chosen in a list in Settings, as names by identifier.
    func appNames(forKey key: String) -> [String: String] {
        dictionary(forKey: key)?.compactMapValues { $0 as? String } ?? [:]
    }
}
