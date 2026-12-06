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

@MainActor @Test func aPickersStepperIsntAmongItsFieldsAccessibilityChildren() throws {
    let window = window()
    let plain = place(NSDatePicker(), in: window, at: NSPoint(x: 20, y: 20))
    let picker = place(StepperlessDatePicker(), in: window, at: NSPoint(x: 20, y: 80))

    // AppKit's own picker lists its stepper, so the stepper exists by now.
    let plainChildren = try #require(plain.cell?.accessibilityChildren())
    #expect(plainChildren.contains { $0 is NSStepperCell })
    // bradipo's leaves it out, so VoiceOver has only the field to stop on.
    let children = try #require(picker.cell?.accessibilityChildren())
    #expect(!children.contains { $0 is NSStepperCell })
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
    #expect(plainField.contains { $0 is NSStepperCell })
    // bradipo's leaves that one out too, and has AppKit's other children, so none of the calendar's buttons stays.
    picker.datePickerStyle = .textFieldAndStepper
    picker.sizeToFit()
    let children = try #require(picker.cell?.accessibilityChildren())
    #expect(!children.contains { $0 is NSStepperCell })
    #expect(children.count == plainField.count { !($0 is NSStepperCell) })
}

@MainActor @Test func pointingAtAPickersStepperFindsItsField() throws {
    let window = window()
    let plain = place(NSDatePicker(), in: window, at: NSPoint(x: 20, y: 20))
    let picker = place(StepperlessDatePicker(), in: window, at: NSPoint(x: 20, y: 80))

    // The middle of the stepper, from where AppKit says it is: at the field's trailing edge, which is on the left in a
    // right-to-left layout.
    let stepper = try #require(plain.cell?.accessibilityChildren()?.first { $0 is NSStepperCell } as? NSStepperCell)
    let overPlainStepper = NSPoint(x: stepper.accessibilityFrame().midX, y: stepper.accessibilityFrame().midY)
    #expect(window.accessibilityHitTest(overPlainStepper) is NSStepperCell)
    // bradipo's picker is laid out like AppKit's, so its stepper is in the same place on it.
    #expect(picker.frame.size == plain.frame.size)
    let dx = onScreen(picker).minX - onScreen(plain).minX
    let dy = onScreen(picker).minY - onScreen(plain).minY
    let overStepper = NSPoint(x: overPlainStepper.x + dx, y: overPlainStepper.y + dy)
    // There, the point finds the date field, which is the picker's cell. So VoiceOver's cursor or Hover Text following
    // the pointer there reads the field's label and time.
    #expect(window.accessibilityHitTest(overStepper) as AnyObject === picker.cell)
}
