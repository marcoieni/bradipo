import Foundation

/// bradipo's first launch on a Mac, which shows nothing but the sloth in the menu bar.
public enum FirstLaunch {
    /// Whether bradipo asks, once its countdown starts, to open at login. Launch at login starts off, and without it
    /// reminders stop after the Mac restarts, without a word. So bradipo asks on its first launch on this Mac, and only
    /// then.
    ///
    /// A first launch is one with nothing saved before it. Once it's used, any version leaves something saved, such
    /// as a setting, a pause, or the break history after a break ends, and asking leaves a note of its own, so bradipo
    /// asks once. Someone who quit an earlier version before any of that is asked too, as on a first launch. A
    /// language chosen for bradipo alone doesn't count: System Settings saves it even before bradipo first runs.
    ///
    /// - Parameters:
    ///   - savedKeys: The keys of what was saved for bradipo before this launch.
    ///   - launchedByLink: Whether a `bradipo://` link launched bradipo, whose action the question would get in the
    ///     way of.
    ///   - launchesAtLogin: Whether bradipo is a login item already, as after the person turned it on and then
    ///     deleted bradipo's settings.
    public static func asksToLaunchAtLogin(savedKeys: some Sequence<String>, launchedByLink: Bool,
                                           launchesAtLogin: Bool) -> Bool {
        !launchedByLink && !launchesAtLogin && savedKeys.allSatisfy { $0 == "AppleLanguages" }
    }
}
