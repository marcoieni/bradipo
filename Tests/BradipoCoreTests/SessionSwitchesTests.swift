import Testing
@testable import bradipo

enum SessionEvent {
    case resignedActive, becameActive, personPresent
}

@Test(arguments: [
    (true, [], false),
    (false, [], false),
    (nil, [], false),
    // AppKit reports a session off the console resigning as bradipo launches.
    (false, [.resignedActive], false),
    (nil, [.resignedActive], false),
    (true, [.resignedActive], true),
    (true, [.resignedActive, .resignedActive], true),
    (true, [.resignedActive, .becameActive], false),
    (false, [.becameActive, .resignedActive], true),
    // A click in the menu bar after a switch away, as over Screen Sharing, where no return to the console follows.
    (true, [.resignedActive, .personPresent], false),
    (true, [.resignedActive, .personPresent, .resignedActive], false),
] as [(Bool?, [SessionEvent], Bool)])
func onlyASwitchAwayFromTheConsoleIsTimeAway(onConsoleAtLaunch: Bool?, events: [SessionEvent], away: Bool) {
    var switches = SessionSwitches()
    switches.launched(onConsole: onConsoleAtLaunch)
    for event in events {
        switch event {
        case .resignedActive: switches.resignedActive()
        case .becameActive: switches.becameActive()
        case .personPresent: switches.notePersonPresent()
        }
    }
    #expect(switches.isAway == away)
}
