@testable import BradipoCore
import Foundation
import Testing

/// The titles that match a query, in the order the search returns them.
private func titles(matching query: String, in titles: [String]) -> [String] {
    SettingsSearch.search(query, in: titles) { $0 }.map(\.item)
}

/// The text of each range the search would highlight in a title.
private func highlights(of query: String, in title: String) -> [String]? {
    SettingsSearch.search(query, in: [title]) { $0 }.first?.matches.map { String(title[$0]) }
}

@Test func searchMatchesPartOfATitle() {
    #expect(titles(matching: "key", in: ["Keyboard", "Hyper Key", "Launcher"]) == ["Keyboard", "Hyper Key"])
}

@Test func searchIgnoresCaseAndAccents() {
    #expect(titles(matching: "CAFE", in: ["Café hours"]) == ["Café hours"])
    // The highlight covers the title's own letters, not the query's.
    #expect(highlights(of: "CAFE", in: "Café hours") == ["Café"])
}

@Test func everyWordOfTheQueryHasToMatch() {
    #expect(titles(matching: "long length", in: ["Long breaks", "Long break length"]) == ["Long break length"])
    // The words can come in any order.
    #expect(titles(matching: "length long", in: ["Long breaks", "Long break length"]) == ["Long break length"])
    #expect(highlights(of: "length long", in: "Long break length") == ["length", "Long"])
}

@Test func emptyQueryFindsNothing() {
    // The window shows its sections instead of results then.
    #expect(titles(matching: "", in: ["Keyboard"]) == [])
    #expect(titles(matching: "   ", in: ["Keyboard"]) == [])
}

@Test func repeatedSearchWordsHighlightEachMatchOnce() {
    // Pasting repeated words should take the same path through the titles as typing each distinct word once.
    #expect(highlights(of: "break length break", in: "Long break length") == ["break", "length"])
}

@Test func matchesAtTheStartOfAWordComeFirst() {
    // "login" only contains "in", while "interval" and "in" start with it.
    #expect(titles(matching: "in", in: ["Launch at login", "Work interval", "Show breaks in screen sharing"])
        == ["Work interval", "Show breaks in screen sharing", "Launch at login"])
}

@Test func highlightPrefersTheStartOfAWord() {
    // "Joining" contains "in" twice before the word "In", whose capital tells the matches apart.
    #expect(highlights(of: "in", in: "Joining In") == ["In"])
}

@Test func aMatchInsideAWordStillCounts() {
    #expect(highlights(of: "ogin", in: "Launch at login") == ["ogin"])
}

@Test func keywordsFindAnItemWithoutHighlightingItsTitle() {
    // The menu called this row "About bradipo" before it moved to the window.
    let found = SettingsSearch.search("about", in: ["Version"], title: { $0 }, keywords: { _ in ["About bradipo"] })
    #expect(found.map(\.item) == ["Version"])
    #expect(found.map(\.matches) == [[]])
}

@Test func wordsFoundInTheTitleAreHighlightedBesideKeywordMatches() {
    // "check" is only in the keyword, "updates" is in both.
    let found = SettingsSearch.search("check updates", in: ["Updates"], title: { $0 }, keywords: { _ in ["Check for Updates"] })
    #expect(found.map { $0.matches.map { String("Updates"[$0]) } } == [["Updates"]])
}

@Test func keywordMatchesComeAfterTitlesThatStartWithTheQuery() {
    // The first result opens as someone types, so a title that says "reset" beats a button that does.
    let keywords = ["Banner size": ["Reset on All Displays"]]
    #expect(SettingsSearch.search("reset", in: ["Banner size", "Reset timer"], title: { $0 }, keywords: { keywords[$0] ?? [] })
        .map(\.item) == ["Reset timer", "Banner size"])
}

@Test func aKeywordThatIsTheWholeQueryComesBeforeOneThatOnlyContainsIt() {
    // In Czech, "záznam" is a log, and also the first word of "záznam obrazovky", a screen recording.
    let keywords = ["Screen sharing": ["Záznam obrazovky"], "Recent days": ["Záznam"]]
    func found(_ query: String) -> [String] {
        SettingsSearch.search(query, in: ["Screen sharing", "Recent days"], locale: Locale(identifier: "cs"),
                              title: { $0 }, keywords: { keywords[$0] ?? [] }).map(\.item)
    }
    #expect(found("záznam") == ["Recent days", "Screen sharing"])
    // As with a whole title, case, accents and spaces around the words don't count.
    #expect(found(" ZAZNAM ") == ["Recent days", "Screen sharing"])
}

@Test func aKeywordThatIsTheWholeQueryComesAfterATitleThatStartsWithIt() {
    // The keyword doesn't start a word of the title, which says whether a section is listed.
    let hits = SettingsSearch.search("log", in: ["Recent days", "Launch at login"], title: { $0 },
                                     keywords: { $0 == "Recent days" ? ["Log"] : [] })
    #expect(hits.map(\.item) == ["Launch at login", "Recent days"])
    #expect(hits.map(\.startsWords) == [true, false])
}

@Test func whatAKeywordSaysInFullOpensBeforeWhereItIsOnlyInsideAWord() {
    func preview(_ query: String, in language: String) -> SettingsSearch.Place? {
        SettingsSearch.results(for: query, in: Locale(identifier: language)).preview
    }
    // German "Spiele", games, is also inside "abspielen", to play, which ends the titles of the sounds.
    #expect(preview("Spiele", in: "de") == .init(section: .apps, setting: .appsHoldingBreaks))
    // Swedish "Återställ förval" is what the button says, and "Återställ förvalt värde", what the buttons of the
    // phrases and the accent color say, contains both words.
    #expect(preview("Återställ förval", in: "sv") == .init(section: .general, setting: .restoreDefaults))
}

@Test func aButtonThatRestoresOneSettingIsFoundWithItsTitleAndToldApartFromTheOneThatRestoresThemAll() {
    func settings(_ query: String) -> [Setting?] {
        SettingsSearch.results(for: query, in: Locale(identifier: "en")).settings.map(\.place.setting)
    }
    // Neither list's title says "restore" or "default", which only its button says, and both say "phrases". The
    // accent color's button, which says the same, is about the color, and Restore Defaults about every setting.
    #expect(settings("restore phrases") == [.shortBreakPhrases, .longBreakPhrases])
    #expect(settings("default phrases") == [.shortBreakPhrases, .longBreakPhrases])
    // Both lists of phrases and the accent color have a button that says "Restore Default", which Reset all settings'
    // "Restore Defaults" only contains.
    #expect(settings("restore default") == [.shortBreakPhrases, .longBreakPhrases, .accentColor, .restoreDefaults])
    // Only the button of Reset all settings says the plural.
    #expect(settings("restore defaults") == [.restoreDefaults])
}

@Test func searchIgnoresCharacterWidth() {
    // Japanese input methods can type Latin letters at full width.
    #expect(titles(matching: "ＧＬＯＷ", in: ["Border glow intensity"]) == ["Border glow intensity"])
}

@Test func aHalfwidthVoicingMarkPrefersTheVoicedKana() {
    let hits = SettingsSearch.search("ｶﾞ", in: ["ｶｾｯﾄ", "ｶﾞﾗｽ"], locale: Locale(identifier: "ja")) { $0 }
    #expect(hits.map(\.item) == ["ｶﾞﾗｽ", "ｶｾｯﾄ"])
}

@Test func aHalfwidthBannerQueryFindsTheDisplayedJapaneseTitle() throws {
    let japanese = Locale(identifier: "ja")
    let results = SettingsSearch.results(for: "ﾊﾞﾅｰ", in: japanese)
    let banner = try #require(results.settings.first { $0.place.setting == .bannerPlacement })
    let title = banner.place.title(in: japanese)
    #expect(banner.matches.map { String(title[$0]) } == ["バナー"])
    #expect(SettingsSearch.results(for: "ﾊﾞﾅｰのサイズと位置", in: japanese).preview == banner.place)
}

@Test func aWidthFoldedHangulMatchHighlightsOnlyTheMatchingDisplayedLetter() {
    // Width folding joins these two halfwidth jamo into one Swift Character.
    #expect(highlights(of: "ﾡ", in: "ﾡￂ") == ["ﾡ"])
    #expect(highlights(of: "ￂ", in: "ﾡￂ") == ["ￂ"])
}

@Test func searchFindsSectionWordsWithoutSpaces() {
    // A section is only offered for a word prefix. "Screen" and "time" both follow another word in these titles.
    let japanese = SettingsSearch.results(for: "画面", in: Locale(identifier: "ja"))
    #expect(japanese.sections.map(\.place.section) == [.breakScreen])
    let chinese = SettingsSearch.results(for: "时间", in: Locale(identifier: "zh-Hans"))
    #expect(chinese.sections.map(\.place.section) == [.workingHours])
}

@Test func searchFindsASettingAndItsSection() {
    let results = SettingsSearch.results(for: "glow")
    #expect(results.sections.isEmpty)
    #expect(results.settings.map(\.place.setting) == [.glowIntensity])
    #expect(results.settings.map(\.place.section) == [.breakScreen])
}

@Test func searchListsAMatchingSectionApartFromItsSettings() {
    let results = SettingsSearch.results(for: "sound")
    #expect(results.sections.map(\.place) == [SettingsSearch.Place(section: .sounds)])
    #expect(results.settings.map(\.place.setting) == [.startSound, .endSound])
}

@Test func aSectionIsOnlyListedWhenTheQueryStartsItsWords() {
    // "Meetings" contains "in", but the window opens the first result, and "in" should open Work interval.
    let results = SettingsSearch.results(for: "in")
    #expect(results.sections.isEmpty)
    #expect(results.settings.first?.place.setting == .workInterval)
    // "m" starts "Meetings" and is only inside "Rhythm".
    #expect(SettingsSearch.results(for: "m").sections.map(\.place.section) == [.meetings])
}

@Test func searchFindsASettingWithTheNameOfItsSection() {
    // Someone may type the section they saw a setting in along with the setting. "general" is in neither the title nor
    // the keywords of Updates, but it starts the title of the General section, which Updates is in.
    let updates = SettingsSearch.Place(section: .general, setting: .updates)
    let results = SettingsSearch.results(for: "general updates")
    #expect(results.settings.map(\.place) == [updates])
    #expect(results.preview == updates)
    // Only some of the words are in the section's title, so the section itself isn't listed.
    #expect(results.sections.isEmpty)
    // The start of the section's name is enough, as it is to list the section.
    #expect(SettingsSearch.results(for: "gen updates").settings.map(\.place) == [updates])
    // The other words find the section's settings as they would on their own.
    #expect(SettingsSearch.results(for: "automation shortcut").settings.map(\.place.setting)
        == [.startShortcut, .endShortcut])
    // When they find none of them, there's nothing to open, not even the section, which the search didn't ask for.
    let nothing = SettingsSearch.results(for: "general zzz")
    #expect(nothing.sections.isEmpty)
    #expect(nothing.settings.isEmpty)
    #expect(nothing.preview == nil)
}

@Test func aSettingFoundWithTheNameOfItsSectionComesInTheOrderOfHowWellItMatches() {
    // "au" starts "Automation", where "scr" starts a word of Run a script when a break starts. "scr" also starts
    // "Screen" of Break screen, where "au" is only inside "Default color", a keyword of Accent color. The window opens
    // the first result, which should be the script, although Break screen comes before Automation in the sidebar.
    #expect(SettingsSearch.results(for: "au scr").preview
        == SettingsSearch.Place(section: .automation, setting: .startScript))
    // In Filipino, "pa" starts "pahinga", break, of "Screen ng pahinga", Break screen, and "Pangkalahatan", General.
    // "lahat", all, is a word of "I-reset ang lahat ng setting", Reset all settings, in General, but only of a keyword
    // of Banner size and position, on the break screen.
    #expect(SettingsSearch.results(for: "pa lahat", in: Locale(identifier: "fil")).settings.map(\.place.setting)
        == [.restoreDefaults, .bannerPlacement])
}

@Test func anItalianSearchFindsASettingWithTheNameOfItsSection() throws {
    // "Generali" is General, and "Aggiornamenti" Updates, whose title the highlight covers.
    let italian = Locale(identifier: "it_IT")
    let hit = try #require(SettingsSearch.results(for: "generali aggiornamenti", in: italian).settings.first)
    #expect(hit.place == SettingsSearch.Place(section: .general, setting: .updates))
    let title = hit.place.title(in: italian)
    #expect(hit.matches.map { String(title[$0]) } == ["Aggiornamenti"])
}

@Test func aWordOfASectionsNameIsHighlightedWhereTheSettingsTitleHasItToo() throws {
    // "working" and "hours" name the Working Hours section, and Days and hours has "hours" too. "tuesday" is a
    // keyword, which isn't highlighted.
    let hit = try #require(SettingsSearch.results(for: "working hours tuesday").settings.first)
    let title = hit.place.title()
    #expect(hit.matches.map { String(title[$0]) } == ["hours"])
    // Typing the section's name and then the setting's title can repeat a word, as "break" in Break screen and Show the
    // break banner. It's highlighted once, as a repeated word is in any search.
    let banner = try #require(SettingsSearch.results(for: "break screen show the break banner").settings.first)
    let bannerTitle = banner.place.title()
    #expect(banner.matches.map { String(bannerTitle[$0]) } == ["Show", "the", "banner", "break"])
}

@Test func aSearchWithTheNameOfASectionKeepsWhatItFindsWithoutIt() {
    // Defer breaks during meetings has "meetings" in its title and "microphone" as a keyword, so the query finds it as
    // it did before. "meetings" also names the Meetings section, where "microphone" would find the ignored apps and the
    // camera switch too, but the section's name only counts for a query that finds nothing otherwise.
    #expect(SettingsSearch.results(for: "meetings microphone").settings.map(\.place.setting) == [.deferDuringMeetings])
}

@Test func searchFindsSettingsByWhatTheMenuCalledThem() {
    #expect(SettingsSearch.results(for: "check for updates").settings.map(\.place.setting) == [.updates])
    #expect(SettingsSearch.results(for: "about").settings.map(\.place.setting) == [.version, .sourceCode])
}

@Test func searchFindsTheMeetingSettingsByTheirDevices() {
    // The ignored apps have the word as a keyword, and the camera switch has it only in "Microphone only".
    #expect(SettingsSearch.results(for: "microphone").settings.map(\.place.setting)
        == [.deferDuringMeetings, .ignoredApps, .cameraHoldsBreaks])
    // The switch has the word in its title, and Defer breaks during meetings only in a keyword, so the switch comes
    // first, and it's what opens as someone types.
    #expect(SettingsSearch.results(for: "camera").settings.map(\.place.setting)
        == [.cameraHoldsBreaks, .deferDuringMeetings])
}

@Test func searchFindsTheCameraSwitchByWhatKeepsTheCameraOn() {
    // Someone whose breaks never come knows what keeps the camera on, rather than what the switch is called.
    #expect(SettingsSearch.results(for: "desk view").settings.map(\.place.setting) == [.cameraHoldsBreaks])
    // "virtual" is only in a keyword and "camera" is in the title, which is enough to find the switch.
    #expect(SettingsSearch.results(for: "virtual camera").settings.map(\.place.setting) == [.cameraHoldsBreaks])
    #expect(SettingsSearch.results(for: "webcam").settings.map(\.place.setting) == [.cameraHoldsBreaks])
}

@Test func searchFindsTheCameraSwitchByMicOnly() {
    // Turning the switch off leaves only the microphone holding breaks, which is how someone may look for it.
    // "mic" starts the keyword's "Microphone", and the other settings with Microphone have no "only".
    #expect(SettingsSearch.results(for: "mic only").settings.map(\.place.setting) == [.cameraHoldsBreaks])
}

@Test(arguments: ["full screen", "fullscreen"])
func searchFindsTheFullScreenSwitch(query: String) {
    #expect(SettingsSearch.results(for: query).preview == .init(section: .apps, setting: .deferInFullScreen))
}

@Test(arguments: ["strict mode", "skip"])
func searchFindsTheStrictBreaksByWhatOtherAppsCallThem(query: String) {
    #expect(SettingsSearch.results(for: query).settings.map(\.place.setting) == [.strictBreaks])
}

@Test func searchFindsTheAppsThatHoldBreaksByWhatTheyAreAndWhereTheyHoldThem() {
    // Someone who doesn't want a break over a game looks for games, or for the app in front, rather than for holding.
    #expect(SettingsSearch.results(for: "game").settings.map(\.place.setting) == [.appsHoldingBreaks])
    #expect(SettingsSearch.results(for: "in front").settings.map(\.place.setting) == [.appsHoldingBreaks])
}

@Test(arguments: ["app open", "background"])
func searchFindsTheSwitchForAppsThatAreOnlyOpen(query: String) {
    #expect(SettingsSearch.results(for: query).settings.map(\.place.setting) == [.holdWhileAppsAreOpen])
}

@Test func searchFindsTheAppListsByTheirButton() {
    // Someone looking to add an app that isn't open or using the microphone looks for what the button says.
    #expect(SettingsSearch.results(for: "add app").settings.map(\.place.setting) == [.ignoredApps, .appsHoldingBreaks])
}

@Test func searchFindsTheWordsAndPunctuationOnButtons() {
    #expect(SettingsSearch.results(for: "Check for Updates…").settings.map(\.place.setting) == [.updates])
    #expect(SettingsSearch.results(for: "Add App…").settings.map(\.place.setting) == [.ignoredApps, .appsHoldingBreaks])
    // In Filipino, the script row's button and the file panel's confirmation use different words.
    let filipino = Locale(identifier: "fil")
    #expect(SettingsSearch.results(for: "Pumili…", in: filipino).settings.map(\.place.setting) == [.startScript, .endScript])
    #expect(SettingsSearch.results(for: "Piliin", in: filipino).settings.map(\.place.setting) == [.startScript, .endScript])
}

@Test func typingThreePeriodsFindsButtonsWithAnEllipsis() {
    for suffix in [".", "..", "..."] {
        #expect(SettingsSearch.results(for: "Check for Updates" + suffix).settings.map(\.place.setting) == [.updates])
    }
    #expect(SettingsSearch.results(for: "Add App...").settings.map(\.place.setting) == [.ignoredApps, .appsHoldingBreaks])
}

@Test func aCompleteSwedishTitleShowsTheCorrectBreakLength() throws {
    // Accent folding also finds “lång” in “Längd”, so both length settings match every word.
    let title = "Längd på lång paus"
    let found = SettingsSearch.results(for: title, in: Locale(identifier: "sv"))
    #expect(found.preview?.setting == .longBreakLength)
    let first = try #require(found.settings.first)
    #expect(first.place.setting == .longBreakLength)
    #expect(first.matches.map { String(title[$0]) } == [title])
}

@Test func aSwedishLongBreakSearchPrefersWordsWithTheTypedAccent() throws {
    let swedish = Locale(identifier: "sv")
    let found = SettingsSearch.results(for: "lång paus", in: swedish)
    #expect(found.preview?.setting == .longBreaks)
    let length = try #require(found.settings.first { $0.place.setting == .longBreakLength })
    let title = length.place.title(in: swedish)
    #expect(length.matches.map { String(title[$0]) } == ["lång", "paus"])
    // The accent-folded match in “Längd på kort paus” is still available below the long-break settings.
    #expect(found.settings.contains { $0.place.setting == .shortBreakLength })
}

@Test func aCompleteBengaliSettingTitlePreviewsAheadOfAPartialSection() {
    let found = SettingsSearch.results(for: "কাজের সময়", in: Locale(identifier: "bn"))
    #expect(found.preview?.setting == .workInterval)
    #expect(found.sections.first?.place.section == .workingHours)
}

@Test func vietnameseAccentsChooseTheBestPreviewAcrossGroups() {
    let vietnamese = Locale(identifier: "vi")
    let code = SettingsSearch.results(for: "Mã", in: vietnamese)
    // The Break Screen section, “Màn hình nghỉ”, matches only after removing the accents.
    #expect(code.sections.first?.place.section == .breakScreen)
    #expect(code.preview?.setting == .sourceCode)
    // With the section's own accent, its word start wins instead.
    #expect(SettingsSearch.results(for: "Mà", in: vietnamese).preview == .init(section: .breakScreen))
}

@Test func omittingAccentsKeepsTheUsualWordStartOrder() {
    let french = Locale(identifier: "fr")
    #expect(SettingsSearch.results(for: "re", in: french).preview == .init(section: .meetings))
    #expect(SettingsSearch.results(for: "pe", in: french).preview?.setting == .workInterval)
    // The typed letter also begins the longer first character of the Marathi Apps title.
    #expect(SettingsSearch.results(for: "अ", in: Locale(identifier: "mr")).preview == .init(section: .apps))
}

@Test func aMalayalamMatchInsideAConjunctHighlightsTheWholeCharacter() throws {
    let title = "സ്ക്രീൻ"
    let hit = try #require(SettingsSearch.search("കാ", in: [title], locale: Locale(identifier: "ml"),
                                                 title: { $0 }).first)
    #expect(!hit.startsWords)
    #expect(hit.matches.map { String(title[$0]) } == ["സ്ക്രീ"])
}

@Test func aTeluguSearchCanPassAConjunctToReachTheNextWord() throws {
    let title = "స్క్రీన్ కాగితం"
    let hit = try #require(SettingsSearch.search("కా", in: [title], locale: Locale(identifier: "te"),
                                                 title: { $0 }).first)
    #expect(hit.startsWords)
    #expect(hit.matches.map { String(title[$0]) } == ["కా"])
}

@Test func aKannadaPartialMatchAdvancesPastItsFirstCharacter() throws {
    let title = "ಶಾರ್ಟ್‌ಕಟ್"
    let hit = try #require(SettingsSearch.search("ಟ", in: [title], locale: Locale(identifier: "kn"),
                                                 title: { $0 }).first)
    // The first ಟ is followed by a virama and a zero-width non-joiner in the same Swift Character.
    #expect(hit.matches.map { String(title[$0]) } == ["ಟ್\u{200C}"])
}

@Test func whitespaceBetweenTitleWordsPreservesThePreviewAndHighlight() throws {
    let swedish = Locale(identifier: "sv")
    let found = SettingsSearch.results(for: "  Längd  på\tlång paus ", in: swedish)
    #expect(found.preview?.setting == .longBreakLength)
    let first = try #require(found.settings.first)
    let title = first.place.title(in: swedish)
    #expect(first.matches.map { String(title[$0]) } == ["Längd på lång paus"])

    let bengali = SettingsSearch.results(for: "কাজের  সময়", in: Locale(identifier: "bn"))
    #expect(bengali.preview?.setting == .workInterval)
}

@Test func theFilipinoWorkIntervalAndWorkingHoursHaveDistinctSearches() {
    let filipino = Locale(identifier: "fil")
    #expect(SettingsSearch.results(for: "Tagal ng trabaho", in: filipino).preview?.setting == .workInterval)
    #expect(SettingsSearch.results(for: "Oras ng trabaho", in: filipino).preview == .init(section: .workingHours))
}

@Test func searchFindsTheWorkingHoursAsASchedule() {
    #expect(SettingsSearch.results(for: "schedule").settings.map(\.place.setting) == [.workingHoursOnly, .workingHours])
    #expect(SettingsSearch.results(for: "weekends").settings.map(\.place.setting) == [.workingHours])
}

@Test func searchFindsTheWorkingHoursByWhatTheirRowsSay() {
    // Each day's row is named after the day, and one without hours says Day off.
    #expect(SettingsSearch.results(for: "thursday").settings.map(\.place.setting) == [.workingHours])
    #expect(SettingsSearch.results(for: "day off").settings.map(\.place.setting) == [.workingHours])
    // The hours of a day come in blocks. A keyword is found by any part of it, so the singular finds them too.
    #expect(SettingsSearch.results(for: "blocks").settings.map(\.place.setting) == [.workingHours])
    #expect(SettingsSearch.results(for: "block").settings.map(\.place.setting) == [.workingHours])
}

@Test func aSearchForADayPointsAtItsRowOfHours() {
    // A long week can leave Sunday's row out of sight below the others, so the result says which row was meant.
    let hours = SettingsSearch.Place(section: .workingHours, setting: .workingHours, weekday: 1)
    #expect(SettingsSearch.results(for: "sunday").preview == hours)
    #expect(SettingsSearch.results(for: "sun").preview == hours)
    // The other words can be in the title. "wed" starts Wednesday, the fourth day from Sunday.
    #expect(SettingsSearch.results(for: "hours wed").settings.map(\.place.weekday) == [4])
    // Or in a keyword that names no day, such as "time".
    #expect(SettingsSearch.results(for: "time sunday").settings.map(\.place.weekday) == [1])
    // "tu" is also inside "Saturday", but it starts only Tuesday's name.
    #expect(SettingsSearch.results(for: "tu").settings.first { $0.place.setting == .workingHours }?.place.weekday == 3)
}

@Test func aSearchForTheWorkingHoursThemselvesPointsAtNoDay() {
    let hours = SettingsSearch.Place(section: .workingHours, setting: .workingHours)
    // "day" ends every day's name, but also starts "Days and hours", which is what it finds first.
    let day = SettingsSearch.results(for: "day").settings.first { $0.place.setting == .workingHours }
    #expect(day?.place == hours)
    // A keyword that isn't a day's name points at the hours as a whole too.
    #expect(SettingsSearch.results(for: "weekends").preview == hours)
}

@Test func anItalianSearchPointsAtTheDayItNames() {
    // The rows are named in Italian, so that's the name someone types.
    #expect(SettingsSearch.results(for: "domenica", in: Locale(identifier: "it_IT")).preview?.weekday == 1)
}

@Test func aSearchForADayPointsAtItWhereTheDaysNamesShareAWord() {
    // Every Hebrew day's name starts with "יום", day, so only the word after it tells them apart: "יום שני" is
    // Monday.
    #expect(SettingsSearch.results(for: "יום שני", in: Locale(identifier: "he")).preview
        == SettingsSearch.Place(section: .workingHours, setting: .workingHours, weekday: 2))
    // Vietnamese starts six of the names with "Thứ". "Ba", typed without accents, also starts "Bảy", but "Thứ Ba" is
    // the whole name of Tuesday, and "Thứ Bảy" of Saturday.
    let vietnamese = Locale(identifier: "vi")
    #expect(SettingsSearch.results(for: "Thứ Ba", in: vietnamese).preview
        == SettingsSearch.Place(section: .workingHours, setting: .workingHours, weekday: 3))
    #expect(SettingsSearch.results(for: "Thứ Bảy", in: vietnamese).preview
        == SettingsSearch.Place(section: .workingHours, setting: .workingHours, weekday: 7))
}

@Test func aHebrewWordThatStartsEveryDaysNamePointsAtNoDay() {
    // Every Hebrew day's name starts with "יום", day, so the word alone doesn't say which day. It finds the hours as a
    // whole rather than Sunday's row, the first.
    let hebrew = Locale(identifier: "he")
    let hours = SettingsSearch.Place(section: .workingHours, setting: .workingHours)
    #expect(SettingsSearch.results(for: "יום", in: hebrew).settings.first { $0.place.setting == .workingHours }?.place
        == hours)
    // "יום חופשי", Day off, is a keyword of the hours. Its second word is in no day's name, which leaves "יום".
    #expect(SettingsSearch.results(for: "יום חופשי", in: hebrew).settings.first { $0.place.setting == .workingHours }?
        .place == hours)
}

@Test func aChineseWordThatStartsEveryDaysNamePointsAtNoDay() {
    // Every Chinese day's name starts with "星期", week, as Sunday's "星期日" does, so the word alone doesn't say which
    // day.
    let chinese = Locale(identifier: "zh-Hans")
    #expect(SettingsSearch.results(for: "星期", in: chinese).settings.first { $0.place.setting == .workingHours }?.place
        == SettingsSearch.Place(section: .workingHours, setting: .workingHours))
}

@Test func aFilipinoWordInsideADaysNamePointsAtNoDay() {
    // "Mga araw ng trabaho", Weekdays, is a keyword of the hours. Of its words, only "ng" is in a day's name, inside
    // Sunday's "Linggo" rather than at the start of a word, so it doesn't name the day.
    let filipino = Locale(identifier: "fil")
    #expect(SettingsSearch.results(for: "Mga araw ng trabaho", in: filipino).settings
        .first { $0.place.setting == .workingHours }?.place
        == SettingsSearch.Place(section: .workingHours, setting: .workingHours))
}

@Test func aFilipinoSearchForADaysHoursPointsAtThatDay() {
    // "oras ng Martes" is Tuesday's hours. "ng", of, is also inside Sunday's "Linggo", so no one day's name has both
    // words, but "Martes" is Tuesday's whole name. Pointing at the hours as a whole would have Return put the keyboard
    // on Monday, the first day with hours, and what's typed next change Monday's hours.
    #expect(SettingsSearch.results(for: "oras ng Martes", in: Locale(identifier: "fil")).preview
        == SettingsSearch.Place(section: .workingHours, setting: .workingHours, weekday: 3))
}

@Test func aDaysWholeNamePointsAtThatDayWhateverTheWordsAroundIt() {
    // "on" is inside "Monday", so no one day's name has both "on" and "tuesday", but "tuesday" is a day's whole name.
    #expect(SettingsSearch.results(for: "hours on tuesday").preview
        == SettingsSearch.Place(section: .workingHours, setting: .workingHours, weekday: 3))
    // Two days' names don't say which of them is meant, so the search points at the hours as a whole.
    #expect(SettingsSearch.results(for: "monday tuesday").preview
        == SettingsSearch.Place(section: .workingHours, setting: .workingHours))
}

@Test func aSearchForADayWithTheNameOfItsSectionPointsAtTheDaysRow() {
    // "working" is in neither the title nor the keywords of the hours, but it starts the title of the Working Hours
    // section, which they're in.
    let tuesday = SettingsSearch.Place(section: .workingHours, setting: .workingHours, weekday: 3)
    #expect(SettingsSearch.results(for: "working hours tuesday").preview == tuesday)
    // One word of the section's title names it, as it lists the section, and the start of the day's name is enough.
    #expect(SettingsSearch.results(for: "working tue").preview == tuesday)
}

@Test func theWordsOfAnItalianSectionsNameDoNotKeepASearchFromItsDay() {
    // "Orario di lavoro" is Working Hours. "di", of, is inside most days' names, as in "martedì", Tuesday, but starts
    // none of their words. Counted toward the day, it would leave no day whose name has a word starting with each
    // word, and point at the hours as a whole, where Return would put the keyboard on the first day with hours.
    #expect(SettingsSearch.results(for: "orario di lavoro mar", in: Locale(identifier: "it_IT")).preview
        == SettingsSearch.Place(section: .workingHours, setting: .workingHours, weekday: 3))
}

@Test func aSearchForTwoDaysWithTheNameOfTheirSectionPointsAtNoDay() {
    // "Giờ làm việc" is Working Hours, "Thứ Tư" Wednesday, and "Thứ Bảy" Saturday. The search names two days, so it
    // points at the hours as a whole. Counting "Thứ" once would leave "Thứ Tư Bảy", where only Wednesday's whole name
    // is, and Return would put the keyboard on Wednesday's hours, and what's typed next change them.
    #expect(SettingsSearch.results(for: "Giờ làm việc Thứ Tư Thứ Bảy", in: Locale(identifier: "vi")).preview
        == SettingsSearch.Place(section: .workingHours, setting: .workingHours))
}

@Test func aSearchThatNamesTwoDaysPointsAtNoDay() {
    let hours = SettingsSearch.Place(section: .workingHours, setting: .workingHours)
    // Turkish "Pazar" is Sunday's whole name, and also starts Monday's, "Pazartesi". With both names in the search,
    // Monday is the only day whose name has a word starting with each word, but the search names Sunday as much as
    // Monday, so it points at the hours as a whole.
    #expect(SettingsSearch.results(for: "Pazar Pazartesi", in: Locale(identifier: "tr")).preview == hours)
    // Vietnamese "Thứ Tư Thứ Bay" names Wednesday, "Thứ Tư", and Saturday, "Thứ Bảy", typed without the accent of
    // "Bảy". It names no one day either. Pointing at Wednesday, the only name typed with all its accents, would have
    // Return put the keyboard on Wednesday's hours, and what's typed next change them.
    let vietnamese = Locale(identifier: "vi")
    #expect(SettingsSearch.results(for: "Thứ Tư Thứ Bay", in: vietnamese).preview == hours)
    // A word can keep some of its accents and not others: "Thư" has the horn of Saturday's "Thứ" but not its acute.
    // Accents don't count in a name, as in a title, so this names Saturday as much as Wednesday.
    #expect(SettingsSearch.results(for: "Thứ Tư Thư Bảy", in: vietnamese).preview == hours)
    // Likewise, Czech "uterý" is Tuesday's "úterý" with only its last accent, after Monday's "pondělí".
    #expect(SettingsSearch.results(for: "pondělí uterý", in: Locale(identifier: "cs")).preview == hours)
}

@Test func aVietnameseDayTypedWithSomeOfItsAccentsIsThatDay() {
    // "Thứ Bay" is Saturday's "Thứ Bảy" with the accents of "Thứ" but not of "Bảy". Accents don't count in a name, as
    // in a title, so it's still Saturday.
    #expect(SettingsSearch.results(for: "Thứ Bay", in: Locale(identifier: "vi")).preview
        == SettingsSearch.Place(section: .workingHours, setting: .workingHours, weekday: 7))
}

@Test func aPersianDayTypedWithASpaceBetweenItsPartsIsThatDay() {
    // Persian writes Tuesday as one word, "سه‌شنبه", with a zero-width non-joiner between its parts, but it's often
    // typed "سه شنبه", with a space. Its last word is Saturday's whole name, "شنبه". Pointing at Saturday would have
    // Return put the keyboard on Saturday's hours, and what's typed next change them.
    let persian = Locale(identifier: "fa")
    func place(_ query: String) -> SettingsSearch.Place? { SettingsSearch.results(for: query, in: persian).preview }
    func hours(_ weekday: Int? = nil) -> SettingsSearch.Place {
        SettingsSearch.Place(section: .workingHours, setting: .workingHours, weekday: weekday)
    }
    #expect(place("سه شنبه") == hours(3))
    // Thursday, "پنجشنبه", is written as one word with no non-joiner, and is often typed with a space too.
    #expect(place("پنج شنبه") == hours(5))
    // Alone, "شنبه" is still Saturday, and Tuesday typed with its non-joiner is still Tuesday.
    #expect(place("شنبه") == hours(7))
    #expect(place("سه\u{200C}شنبه") == hours(3))
    // Saturday's name followed by Tuesday's names two days, so no one day.
    #expect(place("شنبه سه شنبه") == hours())
}

@Test func aSearchForEachDaysNamePointsAtThatDayInEveryLanguage() throws {
    // Other languages can share words between the names, or have one name inside another, as Persian's Saturday,
    // "شنبه", is inside each name from Sunday to Thursday.
    for language in try languages() {
        let locale = Locale(identifier: language)
        // As in the settings window, one search resolves the language's labels for every query.
        let search = SettingsSearch(in: locale)
        for (index, name) in Calendar.current.weekdayNames(in: locale).enumerated() {
            let hours = search.results(for: name).settings.first { $0.place.setting == .workingHours }
            #expect(hours?.place == SettingsSearch.Place(section: .workingHours, setting: .workingHours, weekday: index + 1),
                    "\(language): \(name)")
        }
    }
}

@Test func aSearchForEachDayWithTheNameOfItsSectionPointsAtThatDayInEveryLanguage() throws {
    // A word of the section's name can be inside the days' names, as Italian "di", of, in "Orario di lavoro", Working
    // Hours, is inside "martedì", Tuesday. Someone may type the section's name before the day or after it.
    for language in try languages() {
        let locale = Locale(identifier: language)
        let search = SettingsSearch(in: locale)
        let section = SettingsSection.workingHours.title(in: locale)
        for (index, name) in Calendar.current.weekdayNames(in: locale).enumerated() {
            let day = SettingsSearch.Place(section: .workingHours, setting: .workingHours, weekday: index + 1)
            for query in ["\(section) \(name)", "\(name) \(section)"] {
                #expect(search.results(for: query).preview == day, "\(language): \(query)")
            }
        }
    }
}

@Test func theHoursOwnWordsPointAtNoDayInEveryLanguage() throws {
    // The title and the keywords other than the days' names, such as "Weekdays", are for the hours as a whole, also
    // where one of their words is in a day's name.
    for language in try languages() {
        let locale = Locale(identifier: language)
        let search = SettingsSearch(in: locale)
        let names = Calendar.current.weekdayNames(in: locale)
        let words = [Setting.workingHours.title(in: locale)]
            + Setting.workingHours.keywords(in: locale).filter { !names.contains($0) }
        for query in words {
            let hours = search.results(for: query).settings.first { $0.place.setting == .workingHours }
            #expect(hours?.place == SettingsSearch.Place(section: .workingHours, setting: .workingHours),
                    "\(language): \(query)")
        }
    }
}

@Test func searchFindsTheMenuBarsMomentsByWhatTheyChooseBetween() {
    // The rows' titles name the menu bar and the moment, while their controls are pictures of the sloth and of the
    // countdown, with no words to find.
    let moments: [Setting] = [.menuBarWhileWorking, .menuBarNearBreak, .menuBarDuringBreak]
    #expect(SettingsSearch.results(for: "sloth").settings.map(\.place.setting) == moments)
    #expect(SettingsSearch.results(for: "countdown").settings.map(\.place.setting) == moments)
}

@Test func searchFindsTheMenuBarsMomentsByTheIconThatReplacesTheCountdown() {
    // Someone after an icon in place of the countdown looks for the icon, or for hiding the countdown.
    let moments: [Setting] = [.menuBarWhileWorking, .menuBarNearBreak, .menuBarDuringBreak]
    #expect(SettingsSearch.results(for: "icon").settings.map(\.place.setting) == moments)
    #expect(SettingsSearch.results(for: "hide").settings.map(\.place.setting) == moments)
}

@Test func searchFindsTheBannerPhrasesAsItsText() {
    // The phrases are what the banner says, but their titles name the breaks rather than the banner.
    #expect(SettingsSearch.results(for: "banner text").settings.map(\.place.setting)
        == [.shortBreakPhrases, .longBreakPhrases])
    #expect(SettingsSearch.results(for: "message").settings.map(\.place.setting) == [.shortBreakPhrases, .longBreakPhrases])
}

@Test func searchFindsThePreviewOfABreakByOtherWordsForTryingOneOut() {
    // Someone who wants to see a break without waiting for one might look for a test or a demo of it, rather than a
    // preview, which the title says.
    #expect(SettingsSearch.results(for: "test").settings.map(\.place.setting) == [.previewBreak])
    #expect(SettingsSearch.results(for: "try").settings.map(\.place.setting) == [.previewBreak])
    #expect(SettingsSearch.results(for: "demo").settings.map(\.place.setting) == [.previewBreak])
}

@Test func searchFindsThePreviewOfABreakByWhatItsButtonSaysDuringOne() {
    // During a preview, the button says End Preview, which someone who left the row to change another setting may
    // look for to end it. The title has "preview" but not "end". The row is on the break screen, whose settings it
    // shows.
    #expect(SettingsSearch.results(for: "end preview").settings.map(\.place)
        == [SettingsSearch.Place(section: .breakScreen, setting: .previewBreak)])
}

@Test func searchFindsThePhrasesByTheIdeasTheyStartWith() {
    // The lists start with ideas for what to do in a break, such as rolling your shoulders, and someone looking
    // for them wouldn't know that they're called phrases.
    #expect(SettingsSearch.results(for: "suggestions").settings.map(\.place.setting)
        == [.shortBreakPhrases, .longBreakPhrases])
    #expect(SettingsSearch.results(for: "ideas").settings.map(\.place.setting) == [.shortBreakPhrases, .longBreakPhrases])
    #expect(SettingsSearch.results(for: "exercises").settings.map(\.place.setting)
        == [.shortBreakPhrases, .longBreakPhrases])
}

@Test func searchFindsTheScriptsByOtherWordsForThem() {
    // Someone with a shell command to run, or who knows such a script as a hook, might not look for "script".
    #expect(SettingsSearch.results(for: "shell").settings.map(\.place.setting) == [.startScript, .endScript])
    #expect(SettingsSearch.results(for: "command").settings.map(\.place.setting) == [.startScript, .endScript])
    #expect(SettingsSearch.results(for: "hook").settings.map(\.place.setting) == [.startScript, .endScript])
}

@Test func searchFindsTheShortcutsByTheirAppAndItsOtherNames() {
    // The titles say "shortcut", which "shortcuts", the app's name, doesn't match. Someone might also know the app as
    // Siri Shortcuts, or look for what took over from Automator.
    #expect(SettingsSearch.results(for: "shortcuts").settings.map(\.place.setting) == [.startShortcut, .endShortcut])
    #expect(SettingsSearch.results(for: "siri").settings.map(\.place.setting) == [.startShortcut, .endShortcut])
    #expect(SettingsSearch.results(for: "automator").settings.map(\.place.setting) == [.startShortcut, .endShortcut])
}

@Test func searchDoesNotFindTheShortcutsByCommonWordsInsideTheirKeywords() {
    // A keyword matches anywhere in it, so keywords such as "Workflow" or "Shortcuts app" would list the shortcuts
    // among the settings for working hours or for apps.
    let work = SettingsSearch.results(for: "work").settings.map(\.place.setting)
    #expect(!work.contains(.startShortcut))
    #expect(!work.contains(.endShortcut))
    let app = SettingsSearch.results(for: "app").settings.map(\.place.setting)
    #expect(!app.contains(.startShortcut))
    #expect(!app.contains(.endShortcut))
}

@Test func searchFindsTheScreenSharingSwitchByScreenshotsAndRecordings() {
    // Breaks are hidden from screen capture unless the switch is on. Someone whose screenshots or recordings lack them
    // looks for those, rather than for screen sharing.
    #expect(SettingsSearch.results(for: "screenshot").settings.map(\.place.setting) == [.screenSharing])
    #expect(SettingsSearch.results(for: "recording").settings.map(\.place.setting) == [.screenSharing])
    #expect(SettingsSearch.results(for: "screen recording").settings.map(\.place.setting) == [.screenSharing])
    #expect(SettingsSearch.results(for: "capture").settings.map(\.place.setting) == [.screenSharing])
}

@Test func searchFindsTheScreenSharingSwitchByTheSingularAndThePluralInOtherLanguages() {
    // In these languages neither is inside the other, as Italian "registrazione" isn't in "registrazioni".
    func found(_ query: String, in language: String) -> [Setting?] {
        SettingsSearch.results(for: query, in: Locale(identifier: language)).settings.map(\.place.setting)
    }
    #expect(found("registrazione", in: "it") == [.screenSharing])
    #expect(found("registrazioni", in: "it") == [.screenSharing])
    #expect(found("registrazione dello schermo", in: "it") == [.screenSharing])
    #expect(found("снимок экрана", in: "ru") == [.screenSharing])
    #expect(found("запись экрана", in: "ru") == [.screenSharing])
    #expect(found("צילום מסך", in: "he") == [.screenSharing])
    #expect(found("צילומי מסך", in: "he") == [.screenSharing])
    #expect(found("لقطة شاشة", in: "ar") == [.screenSharing])
    #expect(found("لقطات الشاشة", in: "ar") == [.screenSharing])
    // Where a screen recording is one word, its plural isn't inside the plural without "screen", as Danish
    // "skærmoptagelser" isn't in "optagelser".
    #expect(found("skærmoptagelser", in: "da") == [.screenSharing])
    #expect(found("skärminspelningar", in: "sv") == [.screenSharing])
    #expect(found("schermopnamen", in: "nl") == [.screenSharing])
    // German and Russian have their own words as well as the English one, which takes their plural too.
    #expect(found("Bildschirmfoto", in: "de") == [.screenSharing])
    #expect(found("Bildschirmfotos", in: "de") == [.screenSharing])
    #expect(found("Screenshot", in: "de") == [.screenSharing])
    #expect(found("Screenshots", in: "de") == [.screenSharing])
    #expect(found("Скриншот", in: "ru") == [.screenSharing])
    #expect(found("Скриншоты", in: "ru") == [.screenSharing])
    // What the switch's own detail calls recordings and screenshots.
    #expect(found("화면 기록", in: "ko") == [.screenSharing])
    #expect(found("ภาพถ่ายหน้าจอ", in: "th") == [.screenSharing])
    #expect(found("bản ghi", in: "vi") == [.screenSharing])
}

@Test func theWordForALogStillOpensTheHistoryWhereItIsInsideTheWordsForARecording() {
    // The History's last days have the word for a log as a keyword, and the recordings of the screen sharing switch
    // only contain it.
    func results(_ query: String, in language: String) -> SettingsSearch.Results {
        SettingsSearch.results(for: query, in: Locale(identifier: language))
    }
    let recentDays = SettingsSearch.Place(section: .history, setting: .recentDays)
    #expect(results("záznam", in: "cs").preview == recentDays)
    #expect(results("záznamy", in: "cs").settings.map(\.place.setting) == [.screenSharing])
    #expect(results("záznam obrazovky", in: "cs").settings.map(\.place.setting) == [.screenSharing])
    #expect(results("บันทึก", in: "th").preview == recentDays)
    #expect(results("การบันทึกหน้าจอ", in: "th").settings.map(\.place.setting) == [.screenSharing])
    #expect(results("பதிவு", in: "ta").preview == recentDays)
    #expect(results("திரைப் பதிவுகள்", in: "ta").settings.map(\.place.setting) == [.screenSharing])
    #expect(results("ریکارڈ", in: "ur").preview == recentDays)
    #expect(results("ریکارڈنگ", in: "ur").settings.map(\.place.setting) == [.screenSharing])
}

@Test func searchFindsTheWorkIntervalByHowOftenBreaksCome() {
    // Someone who wants a break every 30 minutes rather than every 20 looks for how often breaks come, which no title
    // says.
    #expect(SettingsSearch.results(for: "break interval").settings.map(\.place.setting) == [.workInterval])
    #expect(SettingsSearch.results(for: "time between breaks").settings.map(\.place.setting) == [.workInterval])
    #expect(SettingsSearch.results(for: "how often").settings.map(\.place.setting) == [.workInterval])
}

@Test func breakFrequencyOpensTheWorkIntervalAheadOfTheLongBreaks() {
    // The work interval has the query as a keyword in full, while the long breaks' frequency only has it inside "Long
    // break frequency". So the work interval comes first, and it's what opens as someone types.
    let found = SettingsSearch.results(for: "break frequency")
    #expect(found.settings.map(\.place.setting) == [.workInterval, .longBreakFrequency])
    #expect(found.preview == .init(section: .rhythm, setting: .workInterval))
}

@Test func theWorkIntervalsKeywordsDoNotFindItForTheLongBreaksOrTheLengths() {
    // None of its keywords says "long" or "length", which find the other settings of the rhythm.
    #expect(SettingsSearch.results(for: "long break frequency").settings.map(\.place.setting) == [.longBreakFrequency])
    #expect(SettingsSearch.results(for: "break length").settings.map(\.place.setting)
        == [.shortBreakLength, .longBreakLength])
}

@Test func breakTimeOpensTheLengthsAheadOfTheWorkInterval() {
    // Someone who types "break time" more likely means how long a break lasts. The work interval's "Time between
    // breaks" has both words, but only the lengths have the query as a whole keyword, so they come first and the
    // short break's opens.
    let found = SettingsSearch.results(for: "break time")
    #expect(found.settings.map(\.place.setting) == [.shortBreakLength, .longBreakLength, .workInterval])
    #expect(found.preview == .init(section: .rhythm, setting: .shortBreakLength))
}

@Test func searchFindsTheLengthsByTheWordForDuration() {
    // The titles say "length", but many people type "duration" for how long a break lasts.
    func settings(_ query: String) -> [Setting?] {
        SettingsSearch.results(for: query).settings.map(\.place.setting)
    }
    #expect(settings("duration") == [.shortBreakLength, .longBreakLength])
    #expect(settings("break duration") == [.shortBreakLength, .longBreakLength])
    // The title says which break it is, so the kind of break still tells the two apart.
    #expect(settings("long break duration") == [.longBreakLength])
}

@Test func searchFindsTheLengthsByOtherWordsForDurationInOtherLanguages() {
    func found(_ query: String, in language: String) -> [Setting?] {
        SettingsSearch.results(for: query, in: Locale(identifier: language)).settings.map(\.place.setting)
    }
    let lengths: [Setting] = [.shortBreakLength, .longBreakLength]
    // The Czech titles have the singular "přestávky", which doesn't have the plural "přestávek" inside it.
    #expect(found("délka přestávek", in: "cs") == lengths)
    // The Danish titles say "længde", length.
    #expect(found("varighed", in: "da") == lengths)
    // The Italian titles have the singular "pausa", which isn't inside the plural, and the French ones the plural "des
    // pauses", which doesn't have the article of the singular.
    #expect(found("durata delle pause", in: "it") == lengths)
    #expect(found("durée de la pause", in: "fr") == lengths)
    // The Hebrew titles say "הפסקה", a break, without the article of "ההפסקה", the break.
    #expect(found("משך ההפסקה", in: "he") == lengths)
}

@Test func breakDurationOpensTheLengthsInEveryLanguage() throws {
    // The work interval can have all the words too, as Filipino "Tagal sa pagitan ng mga pahinga", Time between
    // breaks, has those of "Tagal ng mga pahinga", but only the lengths have the query as a whole keyword.
    for language in try languages() {
        let locale = Locale(identifier: language)
        let query = String(bradipo: "Break duration", locale: locale)
        let found = SettingsSearch.results(for: query, in: locale)
        #expect(found.settings.prefix(2).map(\.place.setting) == [.shortBreakLength, .longBreakLength],
                "\(language): \(query)")
        #expect(found.preview == .init(section: .rhythm, setting: .shortBreakLength), "\(language): \(query)")
    }
}

@Test func theWordForLongDoesNotFindTheShortBreaksLength() {
    // In these languages, a word for length has the one for long inside it, as Turkish "uzunluğu" has "uzun", so the
    // lengths' keywords leave it out.
    for (query, language) in [("uzun mola", "tr"), ("nghỉ dài", "vi"), ("ยาว", "th"), ("pausa llarga", "ca")] {
        let found = SettingsSearch.results(for: query, in: Locale(identifier: language)).settings.map(\.place.setting)
        #expect(found.contains(.longBreakLength), "\(language): \(query)")
        #expect(!found.contains(.shortBreakLength), "\(language): \(query)")
    }
}

@Test func searchFindsTheSnoozeSettingByOtherWordsForPuttingABreakOff() {
    // Someone looking for a way to put a break off might not think of the word "snooze".
    #expect(SettingsSearch.results(for: "postpone").settings.map(\.place.setting) == [.snoozeLength])
}

@Test func searchFindsTheWarningBeforeABreakByWhatOtherAppsCallIt() {
    #expect(SettingsSearch.results(for: "warning").settings.map(\.place.setting) == [.breakWarning])
    #expect(SettingsSearch.results(for: "advance").settings.map(\.place.setting) == [.breakWarning])
    #expect(SettingsSearch.results(for: "notification").settings.map(\.place.setting) == [.breakWarning])
}

@Test func searchFindsTheGracePeriodsByWhatTheBreakDoesMeanwhile() {
    // Someone who doesn't want a break the moment a call ends might look for a wait or a delay, not a grace period.
    #expect(SettingsSearch.results(for: "wait").settings.map(\.place.setting) == [.meetingGracePeriod, .appGracePeriod])
    // A snooze delays a break too.
    #expect(SettingsSearch.results(for: "delay").settings.map(\.place.setting)
        == [.snoozeLength, .meetingGracePeriod, .appGracePeriod])
}

@Test func searchFindsTheGracePeriodAfterWhatHeldTheBreak() {
    // Someone might look for a delay after a call as "meeting delay", and for one after a game as "app delay". Each
    // grace period's title says what held the break, so each query finds only its own.
    #expect(SettingsSearch.results(for: "meeting delay").settings.map(\.place.setting) == [.meetingGracePeriod])
    #expect(SettingsSearch.results(for: "app delay").settings.map(\.place.setting) == [.appGracePeriod])
    // Whatever follows a meeting might be looked for as "meeting", which lists the grace period with the switch.
    #expect(SettingsSearch.results(for: "meeting").settings.map(\.place.setting)
        == [.deferDuringMeetings, .meetingGracePeriod])
}

@Test func anItalianSearchFindsAndHighlightsTheItalianTitles() throws {
    // The window shows the titles in Italian, so someone types Italian words, and the highlight covers them.
    let italian = Locale(identifier: "it_IT")
    let snooze = SettingsSearch.results(for: "posticipo", in: italian).settings
    #expect(snooze.map(\.place.setting) == [.snoozeLength])
    let title = try #require(snooze.first?.place.title(in: italian))
    #expect(title == "Durata del posticipo")
    #expect(snooze.first?.matches.map { String(title[$0]) } == ["posticipo"])
    #expect(SettingsSearch.results(for: "suoni", in: italian).sections.map(\.place.section) == [.sounds])
    // The days of the rows are in Italian too, and found without their accents.
    #expect(SettingsSearch.results(for: "giovedi", in: italian).settings.map(\.place.setting) == [.workingHours])
    // The English words aren't what the window shows.
    #expect(SettingsSearch.results(for: "snooze", in: italian).settings.isEmpty)
}

@Test func aStraightApostropheFindsTheTypographicOneOfAnItalianTitle() throws {
    // Italian titles have "’", as in "all’inizio", where a keyboard types "'". The highlight covers the title's own.
    let italian = Locale(identifier: "it_IT")
    let found = SettingsSearch.results(for: "all'inizio", in: italian).settings
    #expect(found.map(\.place.setting) == [.startSound, .startScript, .startShortcut])
    #expect(found.map(\.place.setting)
        == SettingsSearch.results(for: "all’inizio", in: italian).settings.map(\.place.setting))
    let title = try #require(found.first?.place.title(in: italian))
    #expect(found.first?.matches.map { String(title[$0]) } == ["all’inizio"])
    // A match after an apostrophe still covers its own letters, and a typographic one finds a straight one too.
    #expect(highlights(of: "inizio", in: "Suono all’inizio") == ["inizio"])
    #expect(highlights(of: "dall’orario", in: "Fuori dall'orario") == ["dall'orario"])
}

@Test func anItalianSearchFindsTheSnoozeSettingByTheWordOfTheMenu() {
    // The menu and the banner say "Posticipa", where the setting is "Durata del posticipo".
    #expect(SettingsSearch.results(for: "posticipa", in: Locale(identifier: "it_IT")).settings.map(\.place.setting)
        == [.snoozeLength])
}

@Test func anItalianSearchFindsTheWorkIntervalByHowOftenBreaksCome() {
    func settings(_ query: String) -> [Setting?] {
        SettingsSearch.results(for: query, in: Locale(identifier: "it_IT")).settings.map(\.place.setting)
    }
    #expect(settings("frequenza delle pause") == [.workInterval])
    #expect(settings("ogni quanto") == [.workInterval])
    // Someone may type the singular, which isn't inside the plural "pause". The work interval's keyword "Tempo tra una
    // pausa e l’altra" has it, so the work interval is listed with the long breaks' frequency, and first, as in the
    // sidebar.
    #expect(settings("frequenza pausa") == [.workInterval, .longBreakFrequency])
    #expect(settings("frequenza della pausa lunga") == [.longBreakFrequency])
}

@Test func aRomanianSearchWithTheSingularForABreakFindsTheWorkIntervalFirst() {
    // The singular "pauză" isn't inside the plural "pauze", and the long breaks' frequency has it in "Pauză lungă
    // după". The work interval has it in "Timp între o pauză și alta", so it's listed too, and first, as in the
    // sidebar.
    let found = SettingsSearch.results(for: "frecvență pauză", in: Locale(identifier: "ro"))
    #expect(found.settings.map(\.place.setting) == [.workInterval, .longBreakFrequency])
}

@Test func aTurkishSearchMatchesTheUppercaseOfDotlessI() throws {
    let turkish = Locale(identifier: "tr_TR")
    // The uppercase of the dotless ı in “Çalışma” is I. Folding case in English would miss this section.
    let hit = try #require(SettingsSearch.results(for: "ÇALIŞMA", in: turkish).sections.first)
    #expect(hit.place.section == .workingHours)
    let title = hit.place.title(in: turkish)
    #expect(hit.matches.map { String(title[$0]) } == ["Çalışma"])
}

@Test func aTurkishSearchMatchesTheUppercaseOfDottedI() throws {
    let turkish = Locale(identifier: "tr_TR")
    let result = SettingsSearch.results(for: "RİTİM", in: turkish)
    #expect(result.preview == .init(section: .rhythm))
    let hit = try #require(result.sections.first)
    let title = hit.place.title(in: turkish)
    #expect(hit.matches.map { String(title[$0]) } == ["Ritim"])
    // The capital İ in the text also finds its lowercase i, while ı belongs to a different letter.
    let found = SettingsSearch.search("i", in: ["ısı", "İzmir"], locale: turkish) { $0 }
    #expect(found.map(\.item) == ["İzmir"])
    #expect(found.first?.matches.map { String("İzmir"[$0]) } == ["İ"])
}

@Test func aPastedTurkishDottedIIsDistinctFromDotlessI() {
    let turkish = Locale(identifier: "tr")
    // Pasted text can spell İ with two scalars. It should match its lowercase and leave dotless I out.
    let hits = SettingsSearch.search("I\u{307}", in: ["Işık", "Ritim"], locale: turkish) { $0 }
    #expect(hits.map(\.item) == ["Ritim"])
    let title = "I\u{307}zmir"
    let later = SettingsSearch.search("zmir", in: [title], locale: turkish) { $0 }
    #expect(later.first?.matches.map { String(title[$0]) } == ["zmir"])
}

@Test func aPastedTurkishDottedIPreservesTheRankOfOtherAccents() {
    let turkish = Locale(identifier: "tr")
    let titles = ["ic depolar", "I\u{307}ç mekan"]
    // Both spellings of İÇ should prefer the title with ç, even when that title is decomposed too.
    for query in ["İÇ", "I\u{307}Ç"] {
        let hits = SettingsSearch.search(query, in: titles, locale: turkish) { $0 }
        #expect(hits.map(\.item) == [titles[1], titles[0]])
        #expect(hits.first?.matches.map { String(titles[1][$0]) } == ["I\u{307}ç"])
    }
}

@Test func thaiSearchFindsWordsWithoutSpaces() throws {
    // The word for “automatic” follows another word without a space in the Automation section title.
    let thai = Locale(identifier: "th_TH")
    let hit = try #require(SettingsSearch.results(for: "อัตโนมัติ", in: thai).sections.first)
    #expect(hit.place.section == .automation)
    let title = hit.place.title(in: thai)
    #expect(hit.matches.map { String(title[$0]) } == ["อัตโนมัติ"])

    // A search for “work” also finds the setting that limits reminders to working hours.
    #expect(SettingsSearch.results(for: "ทำงาน", in: thai).settings.contains { $0.place.setting == .workingHoursOnly })
}

@Test func searchFindsTheHistoryByWhatElseItCouldBeCalled() {
    // Someone after a count of their breaks may look for statistics or a log of them, which no title mentions.
    #expect(SettingsSearch.results(for: "statistics").settings.map(\.place.setting) == [.recentDays])
    #expect(SettingsSearch.results(for: "stats").settings.map(\.place.setting) == [.recentDays])
    // "log" also starts "login", in a title, which comes first.
    #expect(SettingsSearch.results(for: "log").settings.map(\.place.setting) == [.launchAtLogin, .recentDays])
}

@Test func searchFindsTheHistorySectionAndTheRowsThatNameIt() {
    let results = SettingsSearch.results(for: "history")
    #expect(results.sections.map(\.place.section) == [.history])
    #expect(results.settings.map(\.place.setting) == [.keepHistory, .clearHistory])
    // The section's title is the whole query, so it's what opens.
    #expect(results.preview == .init(section: .history))
    // What the button says, whose words are both in the title of its row.
    #expect(SettingsSearch.results(for: "Clear History").settings.map(\.place.setting) == [.clearHistory])
}
