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

    /// AppKit can give the stepper its own view instead of just a cell. Once it's laid out, a window hit-tests
    /// that view directly, bypassing the date field. Keep the view and how it steps the date, but have its cell
    /// return the field for either arrow.
    override func didAddSubview(_ subview: NSView) {
        super.didAddSubview(subview)
        guard let stepper = subview as? NSStepper, let old = stepper.cell as? NSStepperCell,
              !(old is StepperCell) else { return }
        let replacement = StepperCell()
        replacement.target = old.target
        replacement.action = old.action
        replacement.minValue = old.minValue
        replacement.maxValue = old.maxValue
        replacement.increment = old.increment
        replacement.doubleValue = old.doubleValue
        replacement.valueWraps = old.valueWraps
        replacement.autorepeat = old.autorepeat
        replacement.controlSize = old.controlSize
        replacement.isEnabled = old.isEnabled
        stepper.cell = replacement
    }

    private final class StepperCell: NSStepperCell {
        override func accessibilityHitTest(_ point: NSPoint) -> Any? {
            guard Thread.isMainThread else { return super.accessibilityHitTest(point) }
            let field = MainActor.assumeIsolated { (controlView?.superview as? StepperlessDatePicker)?.cell }
            return field ?? super.accessibilityHitTest(point)
        }
    }

    /// The date field, which is the picker's accessibility element. It leaves the stepper out of AppKit's children
    /// each time they're read and keeps any others. So it doesn't matter when AppKit makes the stepper, which it does
    /// as the picker is first sized. Marking the stepper as no element isn't enough: it stays among the field's
    /// children, without its arrows, and under the pointer.
    private final class Cell: NSDatePickerCell {
        override func accessibilityChildren() -> [Any]? {
            super.accessibilityChildren()?.filter { !($0 is NSStepperCell || $0 is NSStepper) }
        }

        override func accessibilityHitTest(_ point: NSPoint) -> Any? {
            let hit = super.accessibilityHitTest(point)
            return hit is NSStepperCell || hit is NSStepper ? self : hit
        }
    }
}
