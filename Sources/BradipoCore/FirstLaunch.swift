import Foundation

/// bradipo's first launch on a Mac, which shows nothing but the sloth in the menu bar.
public enum FirstLaunch {
    /// What a launch does about asking to open at login.
    public struct LoginQuestion: Equatable, Sendable {
        /// Whether bradipo asks once its countdown starts.
        public var asksNow: Bool
        /// Whether a later launch still asks, which bradipo saves. It's true while bradipo asks now, and turns false
        /// as the question shows. A link, a click on the sloth that comes first, or a read-only volume leaves the
        /// question to a later launch.
        public var asksLater: Bool

        public init(asksNow: Bool, asksLater: Bool) {
            self.asksNow = asksNow
            self.asksLater = asksLater
        }
    }

    /// Whether bradipo asks to open at login. Launch at login starts off, and without it reminders stop after the Mac
    /// restarts, without a word. So a fresh install asks, once.
    ///
    /// The first launch of a version that asks decides who's new, and saves it, so that what later launches save or
    /// clear, such as a pause, doesn't change it:
    /// - Someone who used bradipo before is never asked.
    /// - A fresh install that a link launched does what the link asks, and asks on the next launch without a link.
    /// - A fresh install that runs from a disk image, or from where it was downloaded, asks once it runs from
    ///   Applications.
    /// - A fresh install launched otherwise asks now.
    ///
    /// bradipo was used before if it saved something of its own. That can't tell a fresh install from an earlier
    /// version that saved nothing: one where no setting was changed, no pause is running, and the break history is
    /// empty, as it is in v0.1.4 and earlier, which keep none, or after a week without a break. Someone upgrading from
    /// it is asked once too, which is harmless: their login item is off.
    ///
    /// - Parameters:
    ///   - saved: Whether bradipo still asks, as an earlier launch saved it, or nil if none has decided yet.
    ///   - usedBefore: Whether something of bradipo's own was saved before this launch.
    ///   - launchedByLink: Whether a `bradipo://` link launched bradipo, whose action the question would get in the
    ///     way of.
    ///   - launchesAtLogin: Whether bradipo is a login item already, as after the person turned it on and then
    ///     deleted bradipo's settings.
    ///   - runsFromReadOnlyVolume: Whether bradipo runs from a disk image, or from the read-only copy that App
    ///     Translocation makes of an app opened where it was downloaded. Such a copy is about to be replaced by one in
    ///     Applications, which is the one to ask in: as a login item, it would add a bundle that goes away. It still
    ///     decides, and saves what it decided, because that copy shares its settings: what this one saves there, such
    ///     as the break history, would otherwise look like earlier use.
    public static func loginQuestion(saved: Bool?, usedBefore: Bool, launchedByLink: Bool, launchesAtLogin: Bool,
                                     runsFromReadOnlyVolume: Bool) -> LoginQuestion {
        guard saved ?? !usedBefore, !launchesAtLogin else { return LoginQuestion(asksNow: false, asksLater: false) }
        return LoginQuestion(asksNow: !launchedByLink && !runsFromReadOnlyVolume, asksLater: true)
    }
}
