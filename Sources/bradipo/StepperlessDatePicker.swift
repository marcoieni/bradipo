import AppKit

/// AppKit's date picker, whose stepper isn't an accessibility element of its own.
///
/// The date field already does what the stepper beside it does. It takes the Increment and Decrement actions that the
/// stepper offers, which step the same part of the date, as do the arrow keys. As an element of its own, the stepper
/// was another stop for VoiceOver after each field, whose value was the stepper's own, 0.5, rather than the date, and
/// another control with the field's name for Voice Control. So the field leaves it out of its children, and a pointer
/// over the stepper, which VoiceOver's cursor and Hover Text can follow, finds the field. On screen and with the mouse,
/// the stepper works as before.
final class StepperlessDatePicker: NSDatePicker {
    override class var cellClass: AnyClass? {
        get { Cell.self }
        // The picker always has this cell.
        set {}
    }

    /// The date field, which is the picker's accessibility element. It leaves the stepper out of AppKit's children
    /// each time they're read, so it doesn't matter when AppKit makes the stepper, which it does as the picker is
    /// first sized, and any other children stay. Marking the stepper as no element isn't enough: it stays among the
    /// field's children, without its arrows, and under the pointer.
    private final class Cell: NSDatePickerCell {
        override func accessibilityChildren() -> [Any]? {
            super.accessibilityChildren()?.filter { !($0 is NSStepperCell) }
        }

        override func accessibilityHitTest(_ point: NSPoint) -> Any? {
            let hit = super.accessibilityHitTest(point)
            return hit is NSStepperCell ? self : hit
        }
    }
}
