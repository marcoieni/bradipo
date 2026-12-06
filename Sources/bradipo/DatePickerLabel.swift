import AppKit

extension NSDatePicker {
    /// Labels the date field, and takes the stepper beside it out of the accessibility tree.
    ///
    /// The field already takes the Increment and Decrement actions that the stepper offers, and they step the same
    /// part of the time, as do the arrow keys. The stepper was only a second element: for VoiceOver, a stop after each
    /// field whose value was the stepper's own 0.5 rather than the time, and for Voice Control, a second control with
    /// the field's name. Marking the stepper as no element would leave it among the field's children, though without
    /// its arrows, so it goes from them instead. AppKit makes the stepper as it sizes the picker, so call this once
    /// the picker has been sized.
    func setAccessibilityLabelHidingStepper(_ label: String) {
        setAccessibilityLabel(label)
        guard let cell, let children = cell.accessibilityChildren(),
              children.contains(where: { $0 is NSStepperCell }) else { return }
        cell.setAccessibilityChildren(children.filter { !($0 is NSStepperCell) })
    }
}
