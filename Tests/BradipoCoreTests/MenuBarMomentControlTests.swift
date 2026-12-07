import AppKit
import BradipoCore
import Testing
@testable import bradipo

/// The menu bar's sloth in the repository, which the app has in its bundle.
private let slothFile = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    .deletingLastPathComponent().appending(path: "Resources/MenuBarSloth.svg")

/// The control of a moment's row in Settings › General, as its SwiftUI view makes it.
@MainActor private func control(for moment: MenuBarCountdown.Moment = .nearBreak) -> MenuBarMomentControl {
    _ = NSApplication.shared
    // The app finds the sloth by its name in its bundle, which the tests don't have, so the file is registered under
    // that name. The name is the whole test process's, so it's registered before every control rather than in the test
    // that draws the sloth, and each control holds the sloth whatever order the tests run in.
    if NSImage.menuBarSloth == nil {
        NSImage(contentsOf: slothFile)?.setName("MenuBarSloth.svg")
    }
    // Otherwise the sloth's segment holds a blank picture, and only the drawing test would fail, with no hint why.
    #expect(NSImage.menuBarSloth != nil, "\(slothFile.path) isn't there")
    return MenuBarMomentControl(moment: moment, title: "Menu bar in the minute before a break",
                                help: "Selecting the countdown in one row also selects it in the rows below.")
}

/// The segments as VoiceOver finds them: the control's cell lists them, in the order of the control's segments.
@MainActor private func segments(of control: MenuBarMomentControl) throws -> [NSAccessibilityElement] {
    let children = try #require(control.cell?.accessibilityChildren())
    return children.compactMap { $0 as? NSAccessibilityElement }
}

/// The sum of the alpha of `image`'s pixels, drawn on the calling thread, or 0 if it can't be drawn.
private func ink(of image: NSImage) -> CGFloat {
    var rect = NSRect(origin: .zero, size: image.size)
    // Asking for the image's pixels is what runs its drawing handler.
    guard let drawn = image.cgImage(forProposedRect: &rect, context: nil, hints: nil) else { return 0 }
    let bitmap = NSBitmapImageRep(cgImage: drawn)
    var ink: CGFloat = 0
    for x in 0..<bitmap.pixelsWide {
        for y in 0..<bitmap.pixelsHigh {
            ink += bitmap.colorAt(x: x, y: y)?.alphaComponent ?? 0
        }
    }
    return ink
}

@MainActor @Test func voiceOverReadsAMomentsControlAsItsRow() throws {
    // The cell is what VoiceOver reads, as a group of radio buttons, rather than the control.
    let cell = try #require(control().cell)
    #expect(cell.accessibilityRole() == .radioGroup)
    #expect(cell.accessibilityLabel() == "Menu bar in the minute before a break")
    // VoiceOver reads the help after the rest, so that it says why choosing here can change the other rows, as the
    // detail under the first row does on screen.
    #expect(cell.accessibilityHelp() == "Selecting the countdown in one row also selects it in the rows below.")
}

@MainActor @Test func voiceOverReadsEachPictureOfAMomentsControlOnceByWhatItShows() throws {
    let segments = try segments(of: control())
    // Each segment is only a picture, whose description VoiceOver reads as the segment's name.
    #expect(segments.map { $0.accessibilityLabel() } == ["Sloth", "Countdown"])
    // A segment with a tooltip would have it as its help, which VoiceOver reads after the name.
    #expect(segments.map { $0.accessibilityHelp() ?? "" } == ["", ""])
}

@MainActor @Test func voiceOverReadsTheSegmentOfWhatTheMomentShowsAsSelected() throws {
    let control = control()
    // A segment's value is 1 while it's selected, which VoiceOver reads as selected, and 0 otherwise.
    control.showsCountdown = true
    #expect(try segments(of: control).map { $0.accessibilityValue() as? Int } == [0, 1])
    control.showsCountdown = false
    #expect(try segments(of: control).map { $0.accessibilityValue() as? Int } == [1, 0])
}

@MainActor @Test func aMomentsControlSaysWhichPictureWasPicked() throws {
    let control = control()
    // Each segment is found by the name of the picture it holds, which is what VoiceOver reads, rather than by its
    // place, so that a control that took one segment for the other would fail here rather than save the sloth for a
    // click on the countdown.
    let names = try segments(of: control).map { $0.accessibilityLabel() }
    let countdown = try #require(names.firstIndex(of: "Countdown"))
    let sloth = try #require(names.firstIndex(of: "Sloth"))
    // A click selects its segment, and the row then saves what the control says was picked.
    control.selectedSegment = countdown
    #expect(control.showsCountdown)
    control.selectedSegment = sloth
    #expect(!control.showsCountdown)
}

@MainActor @Test func theControlsOfTheMomentsAreAllAsWide() {
    // They're in a column, aligned at the row's trailing edge, so with segments as wide as their pictures, those of
    // the break's 1:45, narrower than 19:42 or 00:59, would be out of line with the others.
    let working = control(for: .working)
    let nearBreak = control(for: .nearBreak)
    let duringBreak = control(for: .duringBreak)
    #expect(duringBreak.intrinsicContentSize.width == working.intrinsicContentSize.width)
    #expect(duringBreak.intrinsicContentSize.width == nearBreak.intrinsicContentSize.width)
    // The sloth's segment is as wide as the countdown's, rather than as narrow as the sloth.
    #expect(working.width(forSegment: 0) == working.width(forSegment: 1))
}

@MainActor @Test func theSlothComesFirstInTheLayoutDirection() throws {
    let control = control()
    control.sizeToFit()
    // The segments have a place on screen only in a window, which never comes on screen.
    let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 300, height: 100), styleMask: [.titled],
                          backing: .buffered, defer: false)
    window.contentView?.addSubview(control)
    // From the right in a right-to-left language, as AppKit lays out the segments of a control that follows it.
    control.userInterfaceLayoutDirection = .rightToLeft
    let rightToLeft = try segments(of: control).map { $0.accessibilityFrame().midX }
    #expect(rightToLeft[0] > rightToLeft[1])
    control.userInterfaceLayoutDirection = .leftToRight
    let leftToRight = try segments(of: control).map { $0.accessibilityFrame().midX }
    #expect(leftToRight[0] < leftToRight[1])
}

@MainActor @Test func aMomentsPicturesDrawOffTheMainThread() async throws {
    // The pictures that the segments hold, which the control makes on the main actor, as Settings makes the control.
    let control = control()
    let sloth = try #require(control.image(forSegment: 0))
    let countdown = try #require(control.image(forSegment: 1))
    // AppKit draws an image on whichever thread asks for it, so they're drawn off the main thread, where a drawing
    // handler isolated to the main actor would trap.
    let drawn = await Task.detached { (sloth: ink(of: sloth), countdown: ink(of: countdown)) }.value
    // The sloth, from the file that `control()` registers, and the digits leave ink where they're drawn, which they do
    // only once their drawing handlers have run.
    #expect(drawn.sloth > 0)
    #expect(drawn.countdown > 0)
}
