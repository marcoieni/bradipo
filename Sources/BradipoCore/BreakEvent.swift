/// A break that starts or ends, with its kind, however that happens: one that comes due or is started by hand, and
/// one that runs its full length, is stopped or snoozed, or ends with time away.
///
/// A `BreakTransition` is only what `BreakTimer.tick` does as time passes, which is what the sounds mark. Someone can
/// rely on the end to undo what the start did, such as to resume music that it paused, so no end is left out here.
public enum BreakEvent: Equatable, Sendable {
    case started(BreakKind)
    case ended(BreakKind)

    /// What one change to a timer amounts to, from the timer before it and after it, or nil if no break started or
    /// ended. Restarting the timer during a break resets the break to its full length, or leaves one that has run out
    /// for the next tick to end, so that's neither.
    ///
    /// Compare the timer around each call that changes it, rather than around several. One call starts or ends at
    /// most one break, and a break only starts while none is running, so the phases tell every start and end. Across
    /// several calls, a break that ends and one that starts would look like a break that goes on.
    public init?(from old: BreakTimer, to new: BreakTimer) {
        switch (old.phase, new.phase) {
        case (.working, .resting): self = .started(new.breakKind)
        // Once a break ends, the timer's `breakKind` is the next break's.
        case (.resting, .working): self = .ended(old.breakKind)
        case (.working, .working), (.resting, .resting): return nil
        }
    }
}

extension BreakEvent {
    /// The words that a script or a shortcut is told the event in: `break-start` or `break-end`, and the kind of break,
    /// `short` or `long`. People's scripts and shortcuts compare against them, so they can't change.
    var words: (event: String, kind: String) {
        let (event, kind) = switch self {
        case .started(let kind): ("break-start", kind)
        case .ended(let kind): ("break-end", kind)
        }
        return (event, kind == .short ? "short" : "long")
    }
}
