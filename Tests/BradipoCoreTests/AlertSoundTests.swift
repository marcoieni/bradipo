import BradipoCore
import Foundation
import Testing

@Test func aChosenSoundPlays() {
    #expect(AlertSound.resolve("Hero", default: "Purr") == "Hero")
}

@Test func theDefaultPlaysUntilASoundIsChosen() {
    #expect(AlertSound.resolve(nil, default: "Purr") == "Purr")
    // Settings reads a name that was never saved as empty.
    #expect(AlertSound.resolve("", default: "Purr") == "Purr")
}

@Test func aNameThatIsNotAnAlertSoundFallsBackToTheDefault() {
    // A preference edited by hand would otherwise play nothing while Settings showed no sound chosen.
    #expect(AlertSound.resolve("Chime", default: "Purr") == "Purr")
    // What's saved is the file name, which NSSound looks up, so the name Settings shows for Hero isn't one.
    #expect(AlertSound.resolve("Heroine", default: "Purr") == "Purr")
}

@Test func theDefaultsArePluckAndCrystal() {
    // A default plays without being looked up, so a misspelled one, such as Pur, would play nothing and leave
    // Settings with no sound chosen.
    #expect(AlertSound.all.first { $0.fileName == AlertSound.breakStartDefault }?.title() == "Pluck")
    #expect(AlertSound.all.first { $0.fileName == AlertSound.breakEndDefault }?.title() == "Crystal")
}

@Test func everyAlertSoundIsASoundInTheSystemFolder() throws {
    // The table is copied by hand from the system, and NSSound looks a sound up by its file name, so a misspelled
    // one, such as Sosume, would play nothing while Settings showed it as chosen. NSSound also matches the name's
    // case, which the startup disk ignores, so the test reads the folder's names rather than asking if a file exists.
    let files = Set(try FileManager.default.contentsOfDirectory(atPath: "/System/Library/Sounds"))
    for sound in AlertSound.all {
        #expect(files.contains("\(sound.fileName).aiff"), "No system sound is named \(sound.fileName)")
    }
}

/// The names that System Settings gives the alert sounds in each language, by file name, from its Sound pane.
private let systemSoundNames = URL(
    filePath: "/System/Library/ExtensionKit/Extensions/Sound.appex/Contents/Resources/AlertSounds.loctable")

@Test(.enabled(if: FileManager.default.fileExists(atPath: systemSoundNames.path)))
func eachSoundHasItsNameInSystemSettings() throws {
    // The pop-up names the sounds as System Settings does in bradipo's language, but the names are copied by hand
    // into the strings tables, so a misspelled or outdated one would name a sound that System Settings doesn't list.
    let data = try Data(contentsOf: systemSoundNames)
    let table = try #require(try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
    // The Sound pane uses region codes for Chinese and Portuguese, and “no” for Norwegian Bokmål.
    let systemKeys = ["nb": "no", "pt-BR": "pt_BR", "pt-PT": "pt_PT", "zh-Hans": "zh_CN", "zh-Hant": "zh_TW"]
    for language in try languages() {
        let key = systemKeys[language] ?? language
        // Some of bradipo's languages have no sound names in macOS. Keep the English sound names in those tables.
        let names = try #require((table[key] ?? table["en"]) as? [String: String])
        for sound in AlertSound.all {
            #expect(sound.title(in: Locale(identifier: language)) == names[sound.fileName], "\(language): \(sound.fileName)")
        }
    }
}

@Test func thePopUpListsTheSoundsInTheOrderOfTheirItalianNames() {
    let italian = Locale(identifier: "it_IT")
    #expect(AlertSound.sorted(in: italian).map { $0.title(in: italian) } == [
        "Boop", "Brezza", "Ciottolo", "Cristallo", "Eroe", "Fumetto", "Funky", "Immersione", "Mezzo", "Pizzico", "Pong",
        "Salto", "Sonar", "Sonumi",
    ])
    // In English, the order of `all`.
    #expect(AlertSound.sorted(in: Locale(identifier: "en_GB")).map(\.fileName) == AlertSound.all.map(\.fileName))
}
