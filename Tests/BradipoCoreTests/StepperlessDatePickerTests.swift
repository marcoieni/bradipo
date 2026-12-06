import AppKit
import Testing
@testable import bradipo

/// A time picker like the ones in Settings › Working Hours, in a window, so that it can be hit-tested. The window
/// never comes on screen.
@MainActor private func timePicker(_ picker: NSDatePicker, in window: NSWindow, at origin: NSPoint) -> NSDatePicker {
    picker.datePickerElements = .hourMinute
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
    return NSWindow(contentRect: NSRect(x: 200, y: 200, width: 300, height: 200), styleMask: [.titled],
                    backing: .buffered, defer: false)
}

/// Where the stepper of `picker` is on screen: at its trailing edge, halfway up, in a left-to-right layout.
@MainActor private func overStepper(of picker: NSDatePicker, in window: NSWindow) -> NSPoint {
    let point = NSPoint(x: picker.bounds.maxX - 8, y: picker.bounds.midY)
    return window.convertPoint(toScreen: picker.convert(point, to: nil))
}

@MainActor @Test func aPickersStepperIsntAmongItsFieldsAccessibilityChildren() throws {
    let window = window()
    let plain = timePicker(NSDatePicker(), in: window, at: NSPoint(x: 20, y: 20))
    let picker = StepperlessDatePicker()
    // The label is the picker's, set before AppKit makes the stepper, as nothing has to wait for the stepper now.
    picker.setAccessibilityLabel("Monday, block 1, start")
    _ = timePicker(picker, in: window, at: NSPoint(x: 20, y: 80))

    // AppKit's own picker lists its stepper, so the stepper exists by now.
    let plainChildren = try #require(plain.cell?.accessibilityChildren())
    #expect(plainChildren.contains { $0 is NSStepperCell })
    // bradipo's leaves it out, so VoiceOver has only the field to stop on.
    let children = try #require(picker.cell?.accessibilityChildren())
    #expect(!children.contains { $0 is NSStepperCell })
    #expect(picker.accessibilityLabel() == "Monday, block 1, start")
}

@MainActor @Test func pointingAtAPickersStepperFindsItsField() {
    let window = window()
    let plain = timePicker(NSDatePicker(), in: window, at: NSPoint(x: 20, y: 20))
    let picker = timePicker(StepperlessDatePicker(), in: window, at: NSPoint(x: 20, y: 80))

    // Over AppKit's own picker, the point finds the stepper, so it's a point over a stepper.
    #expect(window.accessibilityHitTest(overStepper(of: plain, in: window)) is NSStepperCell)
    // Over bradipo's, the same point finds the date field, which is the picker's cell. So VoiceOver's cursor or Hover
    // Text following the pointer there reads the field's label and time.
    let hit = window.accessibilityHitTest(overStepper(of: picker, in: window))
    #expect(hit as AnyObject === picker.cell)
}
