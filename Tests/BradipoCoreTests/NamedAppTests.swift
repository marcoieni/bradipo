import BradipoCore
import Foundation
import Testing

@Test func helperAppsBelongToTheOutermostApp() {
    // Electron apps record through a helper app nested inside their frameworks.
    #expect(NamedApp.appBundlePath(
        containing: "/Applications/T3 Code (Beta).app/Contents/Frameworks/T3 Code (Beta) Helper.app/Contents/MacOS/T3 Code (Beta) Helper"
    ) == "/Applications/T3 Code (Beta).app")
    #expect(NamedApp.appBundlePath(containing: "/Applications/OBS.app/Contents/MacOS/OBS") == "/Applications/OBS.app")
}

@Test func appBundleExtensionIgnoresCase() {
    // macOS opens Outer.APP as an app, so its helper belongs to it rather than to Inner.app.
    #expect(NamedApp.appBundlePath(
        containing: "/Applications/Outer.APP/Contents/Frameworks/Inner.app/Contents/MacOS/Inner"
    ) == "/Applications/Outer.APP")
}

@Test func programsOutsideAnAppHaveNoAppBundle() {
    #expect(NamedApp.appBundlePath(
        containing: "/System/Library/PrivateFrameworks/CoreSpeech.framework/corespeechd"
    ) == nil)
    // Only a directory can be a bundle, so an executable that happens to end in .app doesn't count.
    #expect(NamedApp.appBundlePath(containing: "/usr/local/bin/recorder.app") == nil)
}

@Test func helperIsIdentifiedByItsApp() {
    let app = NamedApp(
        executablePath: "/Applications/Discord.app/Contents/Frameworks/Discord Helper.app/Contents/MacOS/Discord Helper",
        bundleID: "com.hnc.Discord.helper"
    ) { path in
        #expect(path == "/Applications/Discord.app")
        return ("com.hnc.Discord", "Discord")
    }
    // Ignoring Discord has to cover every helper, so the helper's own bundle ID isn't used.
    #expect(app == NamedApp(id: "com.hnc.Discord", name: "Discord"))
}

@Test func appWithoutABundleIdentifierIsIdentifiedByItsPath() {
    let app = NamedApp(executablePath: "/Applications/Recorder.app/Contents/MacOS/Recorder", bundleID: "") { _ in
        (nil, "Recorder")
    }
    #expect(app == NamedApp(id: "/Applications/Recorder.app", name: "Recorder"))
}

@Test func appWithAnEmptyBundleIdentifierIsIdentifiedByItsPath() {
    // Foundation can report "" rather than nil, and two such apps mustn't share one identity.
    let app = NamedApp(executablePath: "/Applications/Recorder.app/Contents/MacOS/Recorder", bundleID: "") { _ in
        ("", "Recorder")
    }
    #expect(app == NamedApp(id: "/Applications/Recorder.app", name: "Recorder"))
}

@Test func appChosenOnDiskIsNamedWithoutItsExtension() {
    // Finder can be set to show every file extension, and the name it gives an app then ends in .app.
    let app = NamedApp(appBundlePath: "/Applications/DuckStation.app") { _ in
        ("com.github.stenzek.duckstation", "DuckStation.app")
    }
    #expect(app == NamedApp(id: "com.github.stenzek.duckstation", name: "DuckStation"))
}

@Test func appExtensionIsDroppedFromTheNameWhateverItsCase() {
    // macOS opens Game.APP as an app too.
    let app = NamedApp(appBundlePath: "/Applications/Game.APP") { _ in ("com.example.game", "Game.APP") }
    #expect(app?.name == "Game")
}

@Test func appWhoseNameEndsInAppKeepsItsName() {
    // Only the extension, with its dot, is dropped.
    let app = NamedApp(appBundlePath: "/Applications/WhatsApp.app") { _ in ("net.whatsapp.WhatsApp", "WhatsApp") }
    #expect(app?.name == "WhatsApp")
}

@Test func helperIsNamedAfterItsAppWithoutTheExtension() {
    // The microphone list names a helper's app as Settings names an app chosen on disk, so the two agree.
    let app = NamedApp(
        executablePath: "/Applications/Discord.app/Contents/Frameworks/Discord Helper.app/Contents/MacOS/Discord Helper",
        bundleID: "com.hnc.Discord.helper"
    ) { _ in ("com.hnc.Discord", "Discord.app") }
    #expect(app == NamedApp(id: "com.hnc.Discord", name: "Discord"))
}

@Test func appChosenToIgnoreInsideAnotherIsTheAppItsRecordingsAreCreditedTo() {
    let xcode = "/Applications/Xcode.app"
    let simulator = "/Applications/Xcode.app/Contents/Developer/Applications/Simulator.app"
    // Each bundle has its own identifier, so the two only agree if both look up the same one.
    let apps = [xcode: ("com.apple.dt.Xcode", "Xcode"), simulator: ("com.apple.iphonesimulator", "Simulator")]
    let lookUpApp = { (path: String) -> (identifier: String?, name: String) in apps[path] ?? (nil, path) }
    let chosen = NamedApp(appBundlePath: NamedApp.outermostAppBundlePath(of: simulator), lookUpApp: lookUpApp)
    let recording = NamedApp(executablePath: "\(simulator)/Contents/MacOS/Simulator",
                             bundleID: "com.apple.iphonesimulator", lookUpApp: lookUpApp)
    // Otherwise Simulator would be listed and turned on, but what it records would still hold breaks.
    #expect(chosen == recording)
    // The list shows the app that's ignored.
    #expect(chosen == NamedApp(id: "com.apple.dt.Xcode", name: "Xcode"))
}

@Test func appChosenToIgnoreOutsideAnotherIsItself() {
    #expect(NamedApp.outermostAppBundlePath(of: "/Applications/Discord.app") == "/Applications/Discord.app")
}

@Test func appBundleOnDiskIsIdentifiedByItsInfoPlistAndNamedWithoutItsExtension() throws {
    // A folder of its own, so that no other test or run shares it, and Foundation, which keeps the bundles it has
    // read by path, reads this one afresh.
    let folder = URL.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
    defer { try? FileManager.default.removeItem(at: folder) }
    let bundle = folder.appending(path: "Fixture.app", directoryHint: .isDirectory)
    let contents = bundle.appending(path: "Contents", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: contents, withIntermediateDirectories: true)
    try PropertyListEncoder().encode(["CFBundleIdentifier": "com.example.fixture"])
        .write(to: contents.appending(path: "Info.plist"))
    // Finder names it Fixture.app when it's set to show every file extension, and Fixture otherwise.
    #expect(NamedApp(appBundlePath: bundle.path) == NamedApp(id: "com.example.fixture", name: "Fixture"))
}

@Test func daemonIsIdentifiedByItsBundleIDAndNamedAfterItsExecutable() {
    let app = NamedApp(
        executablePath: "/System/Library/PrivateFrameworks/CoreSpeech.framework/corespeechd",
        bundleID: "com.apple.CoreSpeech"
    ) { _ in
        Issue.record("A daemon has no app bundle to look up")
        return (nil, "")
    }
    #expect(app == NamedApp(id: "com.apple.CoreSpeech", name: "corespeechd"))
}

@Test func programWithoutABundleIDIsIdentifiedByItsPath() {
    // Core Audio reports an empty bundle ID for a command-line program.
    let app = NamedApp(executablePath: "/opt/homebrew/bin/ffmpeg", bundleID: "") { _ in (nil, "") }
    #expect(app == NamedApp(id: "/opt/homebrew/bin/ffmpeg", name: "ffmpeg"))
}

@Test func processThatEndedIsIdentifiedByItsBundleIDAlone() {
    // Without a path, the bundle ID is the only name left.
    let app = NamedApp(executablePath: nil, bundleID: "com.apple.WebKit.GPU") { _ in (nil, "") }
    #expect(app == NamedApp(id: "com.apple.WebKit.GPU", name: "com.apple.WebKit.GPU"))
    #expect(NamedApp(executablePath: nil, bundleID: "") { _ in (nil, "") } == nil)
}

@Test func openAppIsIdentifiedByItsBundleIdentifier() {
    let app = NamedApp(bundleIdentifier: "com.factorio", path: "/Applications/factorio.app", name: "Factorio")
    // The identifier stays the same when the app moves, so it comes before the path.
    #expect(app == NamedApp(id: "com.factorio", name: "Factorio"))
}

@Test func openAppWithoutABundleIdentifierIsIdentifiedByItsPath() {
    // A game that's a bare executable has no bundle, so its path is the executable's.
    let game = NamedApp(bundleIdentifier: nil, path: "/opt/games/nethack", name: "nethack")
    #expect(game == NamedApp(id: "/opt/games/nethack", name: "nethack"))
}

@Test func openAppWithAnEmptyBundleIdentifierIsIdentifiedByItsPath() {
    // Two such apps mustn't share one identity, or having one hold breaks would have the other hold them too.
    let app = NamedApp(bundleIdentifier: "", path: "/Applications/Game.app", name: "Game")
    #expect(app == NamedApp(id: "/Applications/Game.app", name: "Game"))
}

@Test func openAppWithNeitherAnIdentifierNorAPathCannotBeIdentified() {
    #expect(NamedApp(bundleIdentifier: nil, path: nil, name: "Game") == nil)
    #expect(NamedApp(bundleIdentifier: "", path: "", name: "Game") == nil)
}

@Test func appRecordingThroughSeveralHelpersIsListedOnce() {
    let discord = NamedApp(id: "com.hnc.Discord", name: "Discord")
    // The names differ, so only a match on the identifier can merge these entries.
    let helper = NamedApp(id: "com.hnc.Discord", name: "Discord Helper")
    let choices = AppChoices(candidates: [discord, helper], chosen: [])
    #expect(choices.candidates == [discord])
}

@Test func chosenAppIsListedOnlyAsChosen() {
    let discord = NamedApp(id: "com.hnc.Discord", name: "Discord")
    let obs = NamedApp(id: "com.obsproject.obs-studio", name: "OBS")
    // OBS is ignored and still recording.
    let choices = AppChoices(candidates: [discord, obs], chosen: [obs])
    #expect(choices.candidates == [discord])
    #expect(choices.chosen == [obs])
}

@Test func appRenamedSinceItWasChosenIsListedOnlyAsChosen() {
    let safari = NamedApp(id: "com.apple.Safari", name: "Safari")
    // An update renamed the app since it was saved, so only a match on the identifier can tell that it's the same one.
    let saved = NamedApp(id: "com.twitter.twitter-mac", name: "Twitter")
    let open = NamedApp(id: "com.twitter.twitter-mac", name: "X")
    let choices = AppChoices(candidates: [safari, open], chosen: [saved])
    #expect(choices.candidates == [safari])
    #expect(choices.chosen == [saved])
}

@Test func chosenAppIsListedWhileItIsNotACandidate() {
    // An ignored app stays listed while it isn't recording, as an app that holds breaks does while it isn't open.
    let superwhisper = NamedApp(id: "com.superduper.superwhisper", name: "Superwhisper")
    let choices = AppChoices(candidates: [], chosen: [superwhisper])
    #expect(choices.candidates == [])
    #expect(choices.chosen == [superwhisper])
}

@Test func appsAreSortedByNameIgnoringCase() {
    let corespeechd = NamedApp(id: "com.apple.CoreSpeech", name: "corespeechd")
    let discord = NamedApp(id: "com.hnc.Discord", name: "Discord")
    let obs = NamedApp(id: "com.obsproject.obs-studio", name: "OBS")
    // Core Audio lists processes in the order they first opened audio, which means nothing to the person.
    // A case-sensitive sort would put the lowercase daemon name after both apps.
    let candidates = AppChoices(candidates: [obs, discord, corespeechd], chosen: [])
    #expect(candidates.candidates == [corespeechd, discord, obs])
    let chosen = AppChoices(candidates: [], chosen: [obs, corespeechd, discord])
    #expect(chosen.chosen == [corespeechd, discord, obs])
}
