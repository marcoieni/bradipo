import AppKit
import BradipoCore

final class RightToLeftApplication: NSApplication {
    // AppKit also reads this property on a background thread when preparing an alert's icon.
    nonisolated override var userInterfaceLayoutDirection: NSUserInterfaceLayoutDirection { .rightToLeft }
}

// AppKit can keep the Mac's layout direction when only bradipo is set to Persian or Urdu.
let application = Locale.interface.language.characterDirection == .rightToLeft
    ? RightToLeftApplication.shared : NSApplication.shared
let delegate = AppDelegate()
application.setActivationPolicy(.accessory)
application.delegate = delegate
application.run()
