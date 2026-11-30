import AppKit
import BradipoCore

final class BradipoApplication: NSApplication {
    // AppKit can keep the Mac's layout direction when only bradipo is set to Persian or Urdu.
    // Menus and windows should follow the language of their labels in that case.
    private let readsRightToLeft = Locale.interface.language.characterDirection == .rightToLeft

    override var userInterfaceLayoutDirection: NSUserInterfaceLayoutDirection {
        readsRightToLeft ? .rightToLeft : super.userInterfaceLayoutDirection
    }
}

let application = BradipoApplication.shared
let delegate = AppDelegate()
application.setActivationPolicy(.accessory)
application.delegate = delegate
application.run()
