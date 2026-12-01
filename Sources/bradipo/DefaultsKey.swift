import BradipoCore
import Foundation

/// The UserDefaults keys that the app and its settings window share. `AppDelegate` registers a default for each
/// setting that starts out on, with a number, with phrases, or with working hours, unless its key says what its
/// absence leaves. The others start out off or empty, like the `false` that `@AppStorage` falls back to.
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
    /// The raw value of `BreakAccent`. Absent until a color is chosen, which leaves the accent mist blue.
    static let accentColor = "accentColor"
    /// How strong the border glow is, from 0 to 1. Absent until the slider moves, which leaves `BorderGlowIntensity`
    /// at its default.
    static let borderGlowIntensity = "borderGlowStrength"
    static let showBreaksInScreenSharing = "showBreaksInScreenSharing"
    static let breakStartSound = "breakStartSoundEnabled"
    static let breakEndSound = "breakEndSoundEnabled"
    /// A sound's file name, rather than the name Settings shows. Empty until a sound is chosen, which leaves
    /// `BreakSound` playing its default.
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
    /// The raw value of `MenuBarCountdown`. Absent until a choice is made.
    static let menuBarCountdown = "menuBarCountdown"

    /// The preferences shown in Settings. A nil entry uses its control's fallback while the key is absent.
    /// The pause deadline is timer state and survives restoring settings.
    @MainActor private static let settings: [String: Any?] = [
        workSeconds: Int(BreakTimer.defaultWorkDuration), breakSeconds: Int(BreakTimer.defaultShortBreakDuration),
        longBreaksEnabled: true, longBreakSeconds: Int(BreakTimer.defaultLongBreakDuration),
        shortBreaksBeforeLongBreak: BreakTimer.defaultShortBreaksBeforeLongBreak,
        snoozeSeconds: Int(BreakTimer.defaultSnoozeDuration),
        workingHoursOnly: nil, workingHours: WorkingHours.default.rawValue,
        showBreakBanner: true,
        // Registered rather than saved so unedited phrases follow the app's language on its next launch.
        shortBreakPhrases: BreakPhrases.initialText(for: .short), longBreakPhrases: BreakPhrases.initialText(for: .long),
        accentColor: nil, borderGlowIntensity: nil, showBreaksInScreenSharing: nil,
        breakStartSound: nil, breakEndSound: nil, breakStartSoundName: nil, breakEndSoundName: nil,
        breakStartScript: nil, breakEndScript: nil, breakStartShortcut: nil, breakEndShortcut: nil,
        breakStartShortcutName: nil, breakEndShortcutName: nil,
        deferBreaksDuringMeetings: true, cameraHoldsBreaks: true, ignoredMeetingApps: nil, appsHoldingBreaks: nil,
        menuBarCountdown: nil,
    ]

    @MainActor static func registerSettings(in defaults: UserDefaults) {
        defaults.register(defaults: settings.compactMapValues { $0 })
    }

    @MainActor static func restoreSettings(in defaults: UserDefaults) {
        for key in settings.keys { defaults.removeObject(forKey: key) }
    }
}
