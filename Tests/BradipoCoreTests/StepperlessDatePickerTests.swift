import AppKit
import Testing
@testable import bradipo

/// A picker in a window, so that it can be hit-tested. The window never comes on screen. Only the hours and minutes
/// make a picker like the ones in Settings › Working Hours, and with the date too, it's like the one in Until….
@MainActor private func place(_ picker: NSDatePicker, showing elements: NSDatePicker.ElementFlags = .hourMinute,
                              in window: NSWindow, at origin: NSPoint) -> NSDatePicker {
    picker.datePickerElements = elements
    picker.timeZone = .gmt
    // AppKit makes the stepper as it sizes the picker.
    picker.sizeToFit()
    picker.frame.origin = origin
    window.contentView?.addSubview(picker)
    window.contentView?.layoutSubtreeIfNeeded()
    return picker
}

/// A window for the pickers, with the app that windows need.
@MainActor private func window() -> NSWindow {
    _ = NSApplication.shared
    return NSWindow(contentRect: NSRect(x: 200, y: 200, width: 400, height: 400), styleMask: [.titled],
                    backing: .buffered, defer: false)
}

@MainActor private func onScreen(_ picker: NSDatePicker) -> NSRect {
    picker.window?.convertToScreen(picker.convert(picker.bounds, to: nil)) ?? .zero
}

/// Depending on the AppKit version, the stepper is a view or just its cell.
private func isStepper(_ element: Any?) -> Bool {
    element is NSStepper || element is NSStepperCell
}

@MainActor @Test func aPickersStepperIsntAmongItsFieldsAccessibilityChildren() throws {
    let window = window()
    let plain = place(NSDatePicker(), in: window, at: NSPoint(x: 20, y: 20))
    let picker = place(StepperlessDatePicker(), in: window, at: NSPoint(x: 20, y: 80))

    // AppKit's own picker lists its stepper, so the stepper exists by now.
    let plainChildren = try #require(plain.cell?.accessibilityChildren())
    #expect(plainChildren.contains(where: isStepper))
    // bradipo's leaves it out, so VoiceOver has only the field to stop on.
    let children = try #require(picker.cell?.accessibilityChildren())
    #expect(!children.contains(where: isStepper))
}

@MainActor @Test func onlyTheStepperIsLeftOutOfAPickersChildren() throws {
    let window = window()
    // With the date, as in Until…: with only hours and minutes, the calendar style has no children, so both pickers
    // would have none.
    let plain = place(NSDatePicker(), showing: [.yearMonthDay, .hourMinute], in: window, at: NSPoint(x: 20, y: 20))
    let picker = place(StepperlessDatePicker(), showing: [.yearMonthDay, .hourMinute], in: window,
                       at: NSPoint(x: 20, y: 200))

    // As a calendar, AppKit's picker has buttons for the month before, today and the month after, and no stepper.
    plain.datePickerStyle = .clockAndCalendar
    plain.sizeToFit()
    let plainCalendar = try #require(plain.cell?.accessibilityChildren())
    #expect(!plainCalendar.isEmpty)
    // bradipo's keeps them all, as it leaves out only the stepper.
    picker.datePickerStyle = .clockAndCalendar
    picker.sizeToFit()
    #expect(picker.cell?.accessibilityChildren()?.count == plainCalendar.count)

    // Back to a field, AppKit's picker has a stepper again.
    plain.datePickerStyle = .textFieldAndStepper
    plain.sizeToFit()
    let plainField = try #require(plain.cell?.accessibilityChildren())
    #expect(plainField.contains(where: isStepper))
    // bradipo's leaves that one out too, and has AppKit's other children, so none of the calendar's buttons stays.
    picker.datePickerStyle = .textFieldAndStepper
    picker.sizeToFit()
    let children = try #require(picker.cell?.accessibilityChildren())
    #expect(!children.contains(where: isStepper))
    #expect(children.count == plainField.count { !isStepper($0) })
}

@MainActor @Test func pointingAtAPickersStepperFindsItsField() throws {
    let window = window()
    let plain = place(NSDatePicker(), in: window, at: NSPoint(x: 20, y: 20))
    let picker = place(StepperlessDatePicker(), in: window, at: NSPoint(x: 20, y: 80))

    // Use AppKit's own stepper frame so both left-to-right and right-to-left layouts work.
    let stepper = try #require(plain.cell?.accessibilityChildren()?.first(where: isStepper) as? NSAccessibilityProtocol)
    let frame = stepper.accessibilityFrame()
    #expect(picker.frame.size == plain.frame.size)
    let dx = onScreen(picker).minX - onScreen(plain).minX
    let dy = onScreen(picker).minY - onScreen(plain).minY
    // Hit-test both arrows through the window. A stepper with its own view can receive the hit directly.
    for y in [frame.midY - frame.height / 4, frame.midY + frame.height / 4] {
        let overPlainStepper = NSPoint(x: frame.midX, y: y)
        let hit = try #require(window.accessibilityHitTest(overPlainStepper) as? NSAccessibilityProtocol)
        #expect(isStepper(hit) || isStepper(hit.accessibilityParent()))
        let overStepper = NSPoint(x: frame.midX + dx, y: y + dy)
        #expect(window.accessibilityHitTest(overStepper) as AnyObject === picker.cell)
    }
}

@MainActor @Test func aStepperWithItsOwnViewStillStepsTheDate() throws {
    let window = window()
    let plain = place(NSDatePicker(), in: window, at: NSPoint(x: 20, y: 20))
    // Where AppKit only has a cell, bradipo leaves it alone.
    guard plain.subviews.contains(where: isStepper) else { return }
    let picker = place(StepperlessDatePicker(), in: window, at: NSPoint(x: 20, y: 80))
    let stepper = try #require(picker.subviews.first(where: isStepper) as? NSStepper)
    let start = Date(timeIntervalSinceReferenceDate: 9 * 3600)
    picker.dateValue = start
    stepper.doubleValue += stepper.increment
    #expect(stepper.sendAction(stepper.action, to: stepper.target))
    #expect(picker.dateValue != start)
    stepper.doubleValue -= stepper.increment
    #expect(stepper.sendAction(stepper.action, to: stepper.target))
    #expect(picker.dateValue == start)
}
