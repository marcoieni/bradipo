import Foundation

/// An app or another program, named the way the person knows it: Discord rather than the Discord Helper process that
/// records for it. Settings lists the ones recording from the microphone, to ignore.
public struct NamedApp: Hashable, Sendable {
    /// A bundle identifier, or a path for a program without one. Ignoring an app saves it with the name.
    public let id: String
    public let name: String

    public init(id: String, name: String) {
        self.id = id
        self.name = name
    }

    /// Names the program behind an audio process.
    ///
    /// Inside an app bundle, the outermost app names it, so every helper of an app shares the app's identity.
    /// Otherwise, as for a daemon or an XPC service, the process's own bundle ID identifies it,
    /// or its executable path when it has none.
    /// - Parameters:
    ///   - executablePath: Nil when the path can't be read, for example because the process ended.
    ///   - bundleID: The bundle ID Core Audio reports for the process, which is empty for a program without one.
    ///   - lookUpApp: Reads the bundle identifier and display name of the app bundle at a path.
    public init?(executablePath: String?, bundleID: String?,
                 lookUpApp: (String) -> (identifier: String?, name: String)) {
        if let executablePath, let appPath = Self.appBundlePath(containing: executablePath) {
            let app = lookUpApp(appPath)
            // Foundation reports an empty identifier for some bundles without one, which would merge them all.
            let identifier = app.identifier.flatMap { $0.isEmpty ? nil : $0 }
            self.init(id: identifier ?? appPath, name: app.name)
            return
        }
        let executableName = executablePath.flatMap { $0.split(separator: "/").last.map(String.init) }
        if let bundleID, !bundleID.isEmpty {
            self.init(id: bundleID, name: executableName ?? bundleID)
        } else if let executablePath, let executableName {
            self.init(id: executablePath, name: executableName)
        } else {
            return nil
        }
    }

    /// The outermost app bundle on an executable's path, or nil if the executable isn't inside one.
    public static func appBundlePath(containing executablePath: String) -> String? {
        // The last component is the executable itself, which the bundle has to contain.
        let directories = executablePath.split(separator: "/", omittingEmptySubsequences: false).dropLast()
        // macOS treats the extension as case-insensitive.
        guard let app = directories.firstIndex(where: { $0.lowercased().hasSuffix(".app") }) else { return nil }
        return directories[...app].joined(separator: "/")
    }
}

/// Why the Mac seems to be in a meeting: another app has the camera on, or records from the microphone.
public enum MeetingCause: Equatable, Sendable {
    case camera
    /// Nil if the recording process has neither a readable path nor a bundle ID, for example because it ended.
    case microphone(NamedApp?)
}

/// The two lists for choosing apps in Settings: the apps to choose from, and the chosen ones. They're the apps using
/// the microphone and the ignored ones.
public struct AppChoices: Equatable, Sendable {
    /// Apps to choose from that aren't chosen, each listed once.
    public let candidates: [NamedApp]
    /// Every chosen app, whether it's running or not.
    public let chosen: [NamedApp]

    public init(candidates: [NamedApp], chosen: [NamedApp]) {
        let chosenIDs = Set(chosen.map(\.id))
        var listed = Set<String>()
        // An app can record through several helper processes.
        self.candidates = Self.sorted(candidates.filter { !chosenIDs.contains($0.id) && listed.insert($0.id).inserted })
        self.chosen = Self.sorted(chosen)
    }

    private static func sorted(_ apps: [NamedApp]) -> [NamedApp] {
        apps.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}
