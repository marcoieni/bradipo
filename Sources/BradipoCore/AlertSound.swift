import Foundation

/// One of the macOS alert sounds a break can play.
public struct AlertSound: Sendable {
    /// What `NSSound(named:)` takes and Settings saves: the name of the sound's file in /System/Library/Sounds.
    public let fileName: String
    /// The name System Settings shows for the sound in English, which macOS 27 gives in place of the file's.
    private let name: String.LocalizationValue

    /// The name System Settings shows for the sound, in the language of `locale`.
    public func title(in locale: Locale = .interface) -> String {
        String(bradipo: name, locale: locale)
    }

    /// The alert sounds System Settings offers, sorted by their English titles.
    public static let all = [
        Self(fileName: "Tink", name: "Boop"),
        Self(fileName: "Blow", name: "Breeze"),
        Self(fileName: "Pop", name: "Bubble"),
        Self(fileName: "Glass", name: "Crystal"),
        Self(fileName: "Funk", name: "Funky"),
        Self(fileName: "Hero", name: "Heroine"),
        Self(fileName: "Frog", name: "Jump"),
        Self(fileName: "Basso", name: "Mezzo"),
        Self(fileName: "Bottle", name: "Pebble"),
        Self(fileName: "Purr", name: "Pluck"),
        Self(fileName: "Morse", name: "Pong"),
        Self(fileName: "Ping", name: "Sonar"),
        Self(fileName: "Sosumi", name: "Sonumi"),
        Self(fileName: "Submarine", name: "Submerge"),
    ]

    /// The alert sounds sorted by title in the language of `locale`, as the pop-up in Settings lists them.
    public static func sorted(in locale: Locale = .interface) -> [Self] {
        all.map { ($0, $0.title(in: locale)) }
            .sorted { $0.1.compare($1.1, options: .caseInsensitive, locale: locale) == .orderedAscending }
            .map(\.0)
    }

    /// The file names of the sounds a break plays until others are chosen.
    public static let breakStartDefault = "Purr"
    public static let breakEndDefault = "Glass"

    /// The file name of the sound that plays for a saved one, which Settings shows as chosen: the saved sound if it's
    /// an alert sound, or else the default. A name edited by hand would otherwise play nothing while Settings showed
    /// no sound chosen.
    /// - Parameter saved: Nil or empty until a sound is chosen.
    public static func resolve(_ saved: String?, default fallback: String) -> String {
        if let saved, all.contains(where: { $0.fileName == saved }) { return saved }
        return fallback
    }
}
