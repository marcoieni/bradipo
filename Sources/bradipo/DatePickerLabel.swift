import AppKit

extension NSDatePicker {
    /// Labels the date field and the stepper beside it. VoiceOver stops on the stepper as well, and the picker's label
    /// doesn't reach it. AppKit makes the stepper as it sizes the picker, so call this once the picker has been sized.
    func setAccessibilityLabelIncludingStepper(_ label: String) {
        setAccessibilityLabel(label)
        for case let stepper as NSStepperCell in cell?.accessibilityChildren() ?? [] {
            stepper.setAccessibilityLabel(label)
        }
    }
}
