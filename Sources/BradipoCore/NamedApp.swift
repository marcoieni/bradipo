import Foundation

/// An app or another program, named the way the person knows it: Discord rather than the Discord Helper process that
/// records for it. Settings lists the ones recording from the microphone, to ignore, and the open ones, to hold
/// breaks while they're in front or open, and either list can add one chosen on disk.
public struct NamedApp: Hashable, Sendable {
    /// A bundle identifier, or a path for a program without one. Choosing an app in Settings saves it with the name.
    public let id: String
    public let name: String

    public init(id: String, name: String) {
        self.id = id
        self.name = name
    }

    /// Identifies an app by its bundle identifier, or by its path when it has none, as for a game that's a bare
    /// executable. Nil for an app with neither, which Settings can't save.
    /// - Parameter path: Where the app is: its bundle, or its executable for a program outside a bundle.
    public init?(bundleIdentifier: String?, path: String?, name: String) {
        // Foundation reports an empty identifier for some bundles without one, which would merge all such apps.
        guard let id = [bundleIdentifier, path].compactMap(\.self).first(where: { !$0.isEmpty }) else { return nil }
        self.init(id: id, name: name)
    }

    /// Identifies an app bundle as an open app is identified, and names it as Finder does. It's the app that a
    /// recording helper belongs to, or one chosen on disk in Settings, which has to match the app once it's open or
    /// recording.
    /// - Parameter lookUpApp: Reads the bundle identifier and display name of the app bundle at a path.
    public init?(appBundlePath: String,
                 lookUpApp: (String) -> (identifier: String?, name: String) = lookUpApp(at:)) {
        let app = lookUpApp(appBundlePath)
        // Finder can be set to show every file extension.
        let name = Self.hasAppExtension(app.name) ? String(app.name.dropLast(4)) : app.name
        self.init(bundleIdentifier: app.identifier, path: appBundlePath, name: name)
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
                 lookUpApp: (String) -> (identifier: String?, name: String) = lookUpApp(at:)) {
        if let executablePath, let appPath = Self.appBundlePath(containing: executablePath) {
            self.init(appBundlePath: appPath, lookUpApp: lookUpApp)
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
        guard let app = directories.firstIndex(where: hasAppExtension) else { return nil }
        return directories[...app].joined(separator: "/")
    }

    /// The app that the microphone list credits with what an app bundle records: the outermost app around it, as
    /// Xcode is around Simulator, or else the bundle itself. Ignoring an app chosen on disk has to ignore that one.
    public static func outermostAppBundlePath(of path: String) -> String {
        // The bundle's own name ends its path, as an executable's does, so only an app around it is found.
        appBundlePath(containing: path) ?? path
    }

    /// Reads the bundle identifier of the app bundle at a path, and its name as Finder shows it.
    public static func lookUpApp(at path: String) -> (identifier: String?, name: String) {
        (Bundle(path: path)?.bundleIdentifier, FileManager.default.displayName(atPath: path))
    }

    /// Whether a file name ends in .app, which macOS treats as case-insensitive.
    private static func hasAppExtension(_ name: some StringProtocol) -> Bool {
        name.lowercased().hasSuffix(".app")
    }
}

/// Why the Mac seems to be in a meeting: another app has the camera on, or records from the microphone.
public enum MeetingCause: Equatable, Sendable {
    case camera
    /// Nil if the recording process has neither a readable path nor a bundle ID, for example because it ended.
    case microphone(NamedApp?)
}

/// The two lists for choosing apps in Settings: the apps to choose from, and the chosen ones. They're the apps using
/// the microphone and the ignored ones, or the open apps and the ones that hold breaks.
public struct AppChoices: Equatable, Sendable {
    /// Apps to choose from that aren't chosen, each listed once.
    public let candidates: [NamedApp]
    /// Every chosen app, whether it's running or not.
    public let chosen: [NamedApp]

    public init(candidates: [NamedApp], chosen: [NamedApp]) {
        let chosenIDs = Set(chosen.map(\.id))
        var listed = Set<String>()
        // An app can record through several helper processes, or be open more than once, such as two copies of a game.
        self.candidates = Self.sorted(candidates.filter { !chosenIDs.contains($0.id) && listed.insert($0.id).inserted })
        self.chosen = Self.sorted(chosen)
    }

    private static func sorted(_ apps: [NamedApp]) -> [NamedApp] {
        apps.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}
