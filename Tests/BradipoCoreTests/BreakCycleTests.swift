import AppKit
import BradipoCore
import SwiftUI
import Testing
@testable import bradipo

/// The cycle that bradipo starts with, with the numbers given in place of its own.
private func cycle(work: Int = 20 * 60, short: Int = 2 * 60, long: Int? = 5 * 60, shortBreaks: Int = 2) -> BreakCycle {
    BreakCycle(workSeconds: work, shortBreakSeconds: short, longBreakSeconds: long,
               shortBreaksBeforeLongBreak: shortBreaks)
}

private let english = Locale(identifier: "en")

@Test func aCycleIsWorkAndShortBreaksInTurnUpToTheLongBreak() {
    let cycle = cycle()
    #expect(cycle.parts == [.work(0), .shortBreak(0), .work(1), .shortBreak(1), .work(2), .longBreak])
    #expect(cycle.parts.map(cycle.label) == ["20", "2", "20", "2", "20", "5"])
    #expect(cycle.totalSeconds == 69 * 60)
}

@Test func withoutLongBreaksACycleIsOneWorkIntervalAndOneShortBreak() {
    // The count of short breaks stays saved while long breaks are off.
    let cycle = cycle(long: nil, shortBreaks: 6)
    #expect(cycle.parts == [.work(0), .shortBreak(0)])
    #expect(cycle.totalSeconds == 22 * 60)
    #expect(cycle.spoken(in: english)
        == "Work interval · 20 minutes\nShort break · 2 minutes\nThe cycle takes 22 minutes, then repeats.")
}

@Test func moreShortBreaksThanFitAreCounted() {
    #expect(cycle(shortBreaks: 5).parts.count == 12)
    let six = cycle(shortBreaks: 6)
    #expect(six.parts == [.work(0), .shortBreak(0), .shortBreakCount, .work(1), .longBreak])
    #expect(six.parts.map(six.label) == ["20", "2", "×6", "20", "5"])
    // The length is that of all six, drawn or not.
    #expect(six.totalSeconds == (7 * 20 + 6 * 2 + 5) * 60)
}

@Test func aCountOfShortBreaksWithoutLimitNeitherOverflowsNorDrawsThemAll() {
    // The stepper and the field take any count up to this one.
    let cycle = cycle(work: 5999, short: 5999, long: 5999, shortBreaks: .max)
    #expect(cycle.parts.count == 5)
    #expect(cycle.label(of: .shortBreakCount) == "×9223372036854775807")
    #expect(cycle.totalSeconds > .max - 2 * 5999)
    // Settings writes the length out for VoiceOver too, which mustn't stop the app.
    #expect(!cycle.spoken(in: english).isEmpty)
}

@Test func aCycleTakesSavedNumbersAsTheTimerDoes() {
    // A preference edited by hand can be out of range.
    #expect(cycle(work: 0, short: -5, long: 100_000, shortBreaks: 0)
        == cycle(work: 1, short: 1, long: 5999, shortBreaks: 1))
}

@Test func aLengthWithSecondsIsWrittenAsMinutesAndSeconds() {
    #expect(cycle(short: 20).label(of: .shortBreak(0)) == "0:20")
    #expect(cycle(short: 7 * 60 + 5).label(of: .shortBreak(0)) == "7:05")
    #expect(cycle(short: 5999).label(of: .shortBreak(0)) == "99:59")
}

@Test func eachPartOfACycleSaysWhatItIs() {
    let cycle = cycle(short: 20, shortBreaks: 6)
    #expect(cycle.parts.map { cycle.caption(of: $0, in: english) } == [
        "Work interval · 20 min", "Short break · 20 sec", "Short breaks before a long break · 6",
        "Work interval · 20 min", "Long break · 5 min",
    ])
    #expect(cycle.summary(in: english) == "The cycle takes 147 min, then repeats.")
    #expect(cycle.summary(in: Locale(identifier: "it")) == "Il ciclo dura 147 min, poi si ripete.")
}

@Test func voiceOverReadsEachKindOfPartOnceWithItsUnitsInFull() {
    #expect(cycle().spoken(in: english) == """
        Work interval · 20 minutes
        Short break · 2 minutes
        Short breaks before a long break · 2
        Long break · 5 minutes
        The cycle takes 69 minutes, then repeats.
        """)
}

/// A window that never comes on screen, with `content` laid out in it, as wide as the strip is in Settings.
@MainActor private func window(showing content: some View, width: CGFloat = 445) -> NSWindow {
    let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: width, height: 80), styleMask: [.borderless],
                          backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    let view = NSHostingView(rootView: content)
    // The window keeps its size, rather than taking that of its content.
    view.sizingOptions = []
    window.contentView = view
    view.layoutSubtreeIfNeeded()
    return window
}

@MainActor @Test func theRowDrawsLengthsToScaleAndGivesEachTextItsRoom() {
    /// Where the row draws the length of each view, the first with a text 30 points wide and the others with 10.
    func blocks(_ lengths: [Int], in width: CGFloat, gap: CGFloat = 0) -> [ClosedRange<CGFloat>] {
        var blocks: [Int: ClosedRange<CGFloat>] = [:]
        _ = window(showing: ScaledRow(gap: gap) {
            ForEach(lengths.indices, id: \.self) { index in
                VStack(spacing: 0) {
                    GeometryReader { block in
                        let frame = block.frame(in: .global)
                        let _ = blocks[index] = frame.minX...frame.maxX
                        Color.clear
                    }
                    Color.clear.frame(width: index == 0 ? 30 : 10, height: 1)
                }
                .layoutValue(key: LengthKey.self, value: lengths[index])
            }
        }, width: width)
        return lengths.indices.compactMap { blocks[$0] }
    }
    #expect(blocks([20, 2, 20], in: 420) == [0...200, 200...220, 220...420])
    // The first is too short for its text, which leaves less for the others. That makes the second too short as well.
    // Both are in the middle of their text's width.
    #expect(blocks([2, 6, 40], in: 80) == [14...16, 32...38, 40...80])
    // One that isn't a length takes only its text's width.
    #expect(blocks([0, 20, 20], in: 230) == [15...15, 30...130, 130...230])
    // The gap that's part of each view isn't part of its length: these are 200, 20 and 200 points and a gap of 10 each.
    #expect(blocks([20, 2, 20], in: 450, gap: 10) == [0...210, 210...240, 240...450])
    // With too little room, each still has its text's.
    #expect(blocks([1, 1, 1], in: 40) == [15...15, 35...35, 45...45])
}

@MainActor @Test func theStripShowsTheSavedSettings() throws {
    let (defaults, suite) = try registeredDefaults()
    defer { defaults.removePersistentDomain(forName: suite) }
    defaults.set(25 * 60, forKey: DefaultsKey.workSeconds)
    defaults.set(60, forKey: DefaultsKey.breakSeconds)
    defaults.set(10 * 60, forKey: DefaultsKey.longBreakSeconds)
    defaults.set(3, forKey: DefaultsKey.shortBreaksBeforeLongBreak)
    /// What VoiceOver reads for the strip. SwiftUI makes its elements only while an assistive app is on, as this says
    /// that one is. Nothing else runs on the main thread until it's put back.
    func read() -> [String?] {
        let set = NSSelectorFromString("accessibilitySetValue:forAttribute:")
        NSApplication.shared.perform(set, with: true, with: "AXEnhancedUserInterface")
        defer { NSApplication.shared.perform(set, with: false, with: "AXEnhancedUserInterface") }
        let window = window(showing: BreakCycleStrip().defaultAppStorage(defaults))
        let elements = window.contentView?.accessibilityChildren() ?? []
        return elements.map { ($0 as? NSObject)?.value(forKey: "accessibilityValue") as? String }
    }
    // The strip is one element, rather than one for each block and text.
    #expect(read() == [cycle(work: 25 * 60, short: 60, long: 10 * 60, shortBreaks: 3).spoken()])
    defaults.set(false, forKey: DefaultsKey.longBreaksEnabled)
    #expect(read() == [cycle(work: 25 * 60, short: 60, long: nil).spoken()])
}

@MainActor @Test func theStripForgetsThePartPointedAtOnceASettingChanges() throws {
    let (defaults, suite) = try registeredDefaults()
    defer { defaults.removePersistentDomain(forName: suite) }
    let shown = window(showing: BreakCycleStrip().defaultAppStorage(defaults))
    let view = try #require(shown.contentView)
    /// The strip as it's drawn.
    func picture(of view: NSView) throws -> Data {
        let picture = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: picture)
        return try #require(picture.tiffRepresentation)
    }
    /// Whether the strip comes to look like `expected`, or unlike it, within two seconds. SwiftUI updates it in later
    /// turns of the run loop.
    func looks(like expected: Data, _ isLike: Bool = true) throws -> Bool {
        let deadline = Date(timeIntervalSinceNow: 2)
        while try (picture(of: view) == expected) != isLike {
            guard Date() < deadline else { return false }
            RunLoop.main.run(mode: .default, before: Date(timeIntervalSinceNow: 0.01))
        }
        return true
    }
    func pointer(at x: CGFloat) throws -> NSEvent {
        try #require(NSEvent.mouseEvent(
            with: .mouseMoved, location: NSPoint(x: x, y: 50), modifierFlags: [], timestamp: 0,
            windowNumber: shown.windowNumber, context: nil, eventNumber: 0, clickCount: 0, pressure: 0))
    }
    let twoShortBreaks = try picture(of: view)
    // Over the first work interval, both before the change and after it.
    view.mouseEntered(with: try pointer(at: 60))
    #expect(try looks(like: twoShortBreaks, false))

    defaults.set(3, forKey: DefaultsKey.shortBreaksBeforeLongBreak)
    let fresh = window(showing: BreakCycleStrip().defaultAppStorage(defaults))
    let threeShortBreaks = try picture(of: #require(fresh.contentView))
    #expect(try looks(like: threeShortBreaks))
    // The next move of the pointer brings the explanation back, without going to another block first.
    view.mouseMoved(with: try pointer(at: 61))
    #expect(try looks(like: threeShortBreaks, false))
}
