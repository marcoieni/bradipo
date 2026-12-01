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
    /// The apps that hold a due break while they're in front, as names by identifier.
    static let appsHoldingBreaks = "appsHoldingBreaks"
    static let workingHoursOnly = "workingHoursOnly"
    /// The raw value of `WorkingHours`.
    static let workingHours = "workingHours"
    /// The `Date` at which a timed pause ends. Absent while there's none, as it is while reminders are paused
    /// indefinitely, which a relaunch resumes.
    static let pauseEnd = "pauseEnd"
    /// The raw value of `MenuBarCountdown`.
    static let menuBarCountdown = "menuBarCountdown"

    /// The preferences shown in Settings and their values on a fresh install.
    /// The pause deadline is timer state and survives restoring settings.
    @MainActor private static let settings: [String: Any] = [
        workSeconds: Int(BreakTimer.defaultWorkDuration), breakSeconds: Int(BreakTimer.defaultShortBreakDuration),
        longBreaksEnabled: true, longBreakSeconds: Int(BreakTimer.defaultLongBreakDuration),
        shortBreaksBeforeLongBreak: BreakTimer.defaultShortBreaksBeforeLongBreak,
        snoozeSeconds: Int(BreakTimer.defaultSnoozeDuration),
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
        menuBarCountdown: MenuBarCountdown.default.rawValue,
    ]

    @MainActor static func registerSettings(in defaults: UserDefaults) {
        defaults.register(defaults: settings)
    }

    @MainActor static func hasCustomSettings(in defaults: UserDefaults = .standard,
                                            domain: String = kCFPreferencesCurrentApplication as String) -> Bool {
        // Restore only removes values saved by this app. Launch arguments and other domains survive it.
        let saved = defaults.persistentDomain(forName: domain) ?? [:]
        return saved.contains { key, stored in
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
            case shortBreaksBeforeLongBreak: ScheduleLimits.shortBreaks(defaults.integer(forKey: key))
            default:
                if initial is Bool { defaults.bool(forKey: key) } else { defaults.string(forKey: key) ?? "" }
            }
            return !(value as AnyObject).isEqual(initial)
        }
    }

    @MainActor static func restoreSettings(in defaults: UserDefaults) {
        for key in settings.keys { defaults.removeObject(forKey: key) }
    }
}

extension UserDefaults {
    /// The apps chosen in a list in Settings, as names by identifier.
    func appNames(forKey key: String) -> [String: String] {
        dictionary(forKey: key)?.compactMapValues { $0 as? String } ?? [:]
    }
}
