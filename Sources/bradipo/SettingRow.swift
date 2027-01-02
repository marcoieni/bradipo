import BradipoCore
import os
import ServiceManagement
import SwiftUI
import UniformTypeIdentifiers

/// The control for one setting, labeled with the words the catalog gives it.
struct SettingRow: View {
    let setting: Setting
    let host: SettingsHost

    var body: some View {
        switch setting {
        case .workInterval:
            DurationPicker(setting: setting, key: DefaultsKey.workSeconds,
                           presets: [5, 10, 20, 30, 45, 60].map { $0 * 60 }, apply: host.apply)
        case .shortBreakLength:
            DurationPicker(setting: setting, key: DefaultsKey.breakSeconds, presets: [20, 30, 60, 120, 300],
                           apply: host.apply)
        case .longBreaks:
            SavedToggle(setting: setting, key: DefaultsKey.longBreaksEnabled, apply: host.apply)
        case .longBreakLength:
            DependentRow(on: DefaultsKey.longBreaksEnabled) {
                DurationPicker(setting: setting, key: DefaultsKey.longBreakSeconds,
                               presets: [5, 10, 15, 20, 30].map { $0 * 60 }, apply: host.apply)
            }
        case .longBreakFrequency:
            DependentRow(on: DefaultsKey.longBreaksEnabled) { ShortBreakCount(apply: host.apply) }
        case .breakWarning:
            DurationPicker(setting: setting, key: DefaultsKey.breakWarningSeconds, presets: [5, 10, 20, 30, 60],
                           canBeOff: true, apply: host.apply)
        case .strictBreaks:
            SavedToggle(setting: setting, key: DefaultsKey.strictBreaks, apply: host.apply)
        case .snoozeLength:
            BreakDelayPicker(setting: setting, key: DefaultsKey.snoozeSeconds, apply: host.apply)
        case .workingHoursOnly:
            SavedToggle(setting: setting, key: DefaultsKey.workingHoursOnly, apply: host.apply)
        case .workingHours:
            DependentRow(on: DefaultsKey.workingHoursOnly) { WorkingWeek(apply: host.apply) }
        case .previewBreak:
            PreviewBreak(overlay: host.overlay)
        case .showBanner:
            // The glow's slider sets the overlay's intensity as it moves, so the detail follows it.
            SavedToggle(setting: setting, key: DefaultsKey.showBreakBanner,
                        detail: Setting.showBannerDetail(glowIntensity: host.overlay.intensity.value),
                        apply: host.apply)
        case .bannerPlacement:
            BannerReset(host: host)
        case .shortBreakPhrases:
            DependentRow(on: DefaultsKey.showBreakBanner) { PhrasesEditor(setting: setting, kind: .short) }
        case .longBreakPhrases:
            DependentRow(on: DefaultsKey.showBreakBanner) { LongBreakPhrases(setting: setting) }
        case .accentColor:
            AccentPicker(overlay: host.overlay)
        case .glowIntensity:
            GlowSlider(overlay: host.overlay)
        case .screenSharing:
            SavedToggle(setting: setting, key: DefaultsKey.showBreaksInScreenSharing, apply: host.apply)
        case .startSound:
            SoundRow(setting: setting, sound: .start)
        case .endSound:
            SoundRow(setting: setting, sound: .end)
        case .startScript:
            ScriptRow(setting: setting, key: DefaultsKey.breakStartScript)
        case .endScript:
            ScriptRow(setting: setting, key: DefaultsKey.breakEndScript)
        case .startShortcut:
            ShortcutRow(setting: setting, key: DefaultsKey.breakStartShortcut,
                        nameKey: DefaultsKey.breakStartShortcutName)
        case .endShortcut:
            ShortcutRow(setting: setting, key: DefaultsKey.breakEndShortcut, nameKey: DefaultsKey.breakEndShortcutName)
        case .deferDuringMeetings:
            SavedToggle(setting: setting, key: DefaultsKey.deferBreaksDuringMeetings, apply: host.apply)
        case .cameraHoldsBreaks:
            DependentRow(on: DefaultsKey.deferBreaksDuringMeetings) {
                SavedToggle(setting: setting, key: DefaultsKey.cameraHoldsBreaks, apply: host.apply)
            }
        case .meetingGracePeriod:
            DependentRow(on: DefaultsKey.deferBreaksDuringMeetings) {
                BreakDelayPicker(setting: setting, key: DefaultsKey.meetingGracePeriodSeconds, apply: host.apply)
            }
        case .ignoredApps:
            // The apps using the microphone now, then the ignored ones. While nothing can be ignored, the greyed-out
            // list doesn't read the microphone.
            DependentRow(on: DefaultsKey.deferBreaksDuringMeetings) {
                AppList(setting: setting, chosen: host.ignoredApps, candidatesFirst: true,
                        candidateDetail: String(bradipo: "Using the microphone"),
                        emptyText: String(bradipo: "No apps are using the microphone"),
                        addedBundle: NamedApp.outermostAppBundlePath(of:),
                        readCandidates: MicrophoneMonitor.recordingApps)
            }
        case .deferInFullScreen:
            SavedToggle(setting: setting, key: DefaultsKey.deferBreaksInFullScreen, apply: host.apply)
        case .appGracePeriod:
            BreakDelayPicker(setting: setting, key: DefaultsKey.appGracePeriodSeconds, apply: host.apply)
        case .holdWhileAppsAreOpen:
            SavedToggle(setting: setting, key: DefaultsKey.holdBreaksWhileAppsAreOpen, apply: host.apply)
        case .appsHoldingBreaks:
            AppsHoldingBreaks(chosen: host.appsHoldingBreaks)
        case .keepHistory:
            // Turning the history off only stops adding breaks to it: what it holds stays for Clear History. Applying
            // sets the timer, and the store reads the switch as the timer is set, so it forgets the break that's
            // running and doesn't add it if the switch is back on by the time it ends.
            SavedToggle(setting: setting, key: DefaultsKey.keepBreakHistory, apply: host.apply)
        case .recentDays:
            // Not greyed out while the history is off, as the week still shows the breaks that it kept.
            RecentDays(history: host.history)
        case .clearHistory:
            ClearHistory(history: host.history)
        case .launchAtLogin:
            LoginToggle(login: host.login)
        case .menuBarWhileWorking:
            MenuBarMoment(setting: setting, moment: .working, apply: host.apply)
        case .menuBarNearBreak:
            MenuBarMoment(setting: setting, moment: .nearBreak, apply: host.apply)
        case .menuBarDuringBreak:
            MenuBarMoment(setting: setting, moment: .duringBreak, apply: host.apply)
        case .version:
            LabeledContent { Text(About.version) } label: { RowLabel(setting) }
        case .updates:
            LabeledContent {
                Button(host.updater.progress ?? String(bradipo: "Check for Updates…")) {
                    host.updater.checkForUpdates()
                }
                    .takesSearchFocus()
                    .disabled(host.updater.progress != nil)
            } label: {
                RowLabel(setting)
            }
        case .restoreDefaults:
            RestoreDefaults(host: host)
        case .sourceCode:
            LabeledContent {
                VStack(alignment: .trailing, spacing: 2) {
                    Link("github.com/marcoieni/bradipo", destination: About.repository)
                        .takesSearchFocus()
                    if let commit = About.commit {
                        HStack(spacing: 4) {
                            Text(String(bradipo: "Commit"))
                            Link(String(commit.prefix(12)), destination: About.repository.appending(path: "commit/\(commit)"))
                        }
                    }
                }
            } label: {
                RowLabel(setting)
            }
        }
    }
}

extension ContainerValues {
    /// The day of the working hours that a row of the form is for, from 1 for Sunday as in `Calendar`. A search for
    /// the day's name points at its row.
    var weekday: Int? {
        get { self[WeekdayKey.self] }
        set { self[WeekdayKey.self] = newValue }
    }

    private struct WeekdayKey: ContainerValueKey {
        static let defaultValue: Int? = nil
    }
}

/// The place of the setting that a row is for, and where the settings window keeps which place has the keyboard. A
/// search result puts the keyboard on the setting's control, or on the day's of the working hours.
struct SearchFocus {
    let place: SettingsSearch.Place
    let focus: FocusState<SettingsSearch.Place?>.Binding
}

extension EnvironmentValues {
    /// The settings window gives each row its place, which the row's control takes the keyboard for.
    var searchFocus: SearchFocus? {
        get { self[SearchFocusKey.self] }
        set { self[SearchFocusKey.self] = newValue }
    }

    private struct SearchFocusKey: EnvironmentKey {
        static var defaultValue: SearchFocus? { nil }
    }

    /// Shows a setting elsewhere in the settings window, as a click on a search result does. A row links to the setting
    /// with it.
    var showSetting: (@MainActor (SettingsSearch.Place) -> Void)? {
        get { self[ShowSettingKey.self] }
        set { self[ShowSettingKey.self] = newValue }
    }

    private struct ShowSettingKey: EnvironmentKey {
        static var defaultValue: (@MainActor (SettingsSearch.Place) -> Void)? { nil }
    }
}

/// Takes the keyboard for a search result that points at the row's setting, or at a day of the working hours. It's on
/// the setting's control rather than on its row, where the keyboard would go to the row's first control that takes it,
/// such as the ⓘ button before the control.
///
/// Only a control that can take the keyboard answers for its place. For one that can't, SwiftUI would give the
/// keyboard to another control, such as another setting's text field, where typing would change that setting. With no
/// control for the place, the keyboard stays where it is. It reads keyboard navigation only as the row updates, so a
/// control can still answer for its place after keyboard navigation is turned off while its section shows, as with
/// Control-F7. `SettingsView` then gives the keyboard back.
private struct SearchFocusTarget: ViewModifier {
    let weekday: Int?
    /// Whether the control takes typing, as text does, which it takes the keyboard for even while keyboard navigation is
    /// off in System Settings. Other controls take it only while it's on.
    let typing: Bool
    @Environment(\.searchFocus) private var searchFocus
    @Environment(\.isEnabled) private var isEnabled

    func body(content: Content) -> some View {
        if let searchFocus, isEnabled, typing || NSApp.isFullKeyboardAccessEnabled {
            let place = searchFocus.place
            content.focused(searchFocus.focus,
                            equals: .init(section: place.section, setting: place.setting, weekday: weekday))
        } else {
            content
        }
    }
}

/// A row's title, with a line of detail under it where there's something to add, and a button after the title that
/// shows more about a setting that has more to say. A link to another setting, or a problem with the setting, takes
/// the detail's place.
private struct RowLabel: View {
    /// A link to a setting elsewhere in Settings, out of sight, such as the switch in another section that a greyed-out
    /// row waits for.
    struct SettingLink {
        let words: String
        let place: SettingsSearch.Place
    }

    /// What keeps a setting from working, such as a script's file that's missing. The row marks it as a warning, so
    /// that it doesn't pass for a hint.
    struct Problem {
        /// Inline Markdown, whose code shows in a monospaced font, as in an info.
        let words: String
        /// What a click on the problem does to fix it, such as opening the place in System Settings that the words
        /// name.
        let fix: (() -> Void)?

        init(_ words: String, fix: (() -> Void)? = nil) {
            self.words = words
            self.fix = fix
        }
    }

    let title: String
    let detail: String?
    let info: String?
    let link: SettingLink?
    let problem: Problem?
    @Environment(\.showSetting) private var showSetting

    init(title: String, detail: String?, info: String? = nil, link: SettingLink? = nil, problem: Problem? = nil) {
        self.title = title
        self.detail = detail
        self.info = info
        self.link = link
        self.problem = problem
    }

    /// Labels a setting with the catalog's words. A detail given here replaces the catalog's.
    init(_ setting: Setting, detail: String? = nil, link: SettingLink? = nil, problem: Problem? = nil) {
        self.init(title: setting.title(), detail: detail ?? setting.detail(), info: setting.info(), link: link,
                  problem: problem)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            // On the title's baseline, where the button doesn't make the line taller and so move the row's control.
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(title)
                    .rowTextStyle(.primary)
                if let info { InfoButton(title: title, info: info) }
            }
            if let problem {
                ProblemLine(problem: problem)
            } else if let link {
                Button { showSetting?(link.place) } label: {
                    Text(link.words)
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .buttonStyle(.link)
                // Voice Control can also use the name of what it shows, which is shorter to say. That setting is in
                // another section, so the two are never on screen together.
                .accessibilityInputLabels([Text(verbatim: link.words), Text(verbatim: link.place.title())])
                // It leads to what turns the row on, so it works while the row is greyed out.
                .environment(\.isEnabled, true)
            } else if let detail {
                Text(detail)
                    .font(.subheadline)
                    .rowTextStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// A row's problem, after a triangle like the one that System Settings marks a warning with. Only the triangle is
/// colored: words in its yellow wouldn't be legible on a light background, as even the darker one is short of the 4.5:1
/// that WCAG asks of text, while a hint's grey and a link's blue are, in either appearance and with Increase Contrast.
private struct ProblemLine: View {
    let problem: RowLabel.Problem
    @Environment(\.colorScheme) private var colorScheme

    /// The triangle's color in the light appearance. What has to be seen is the triangle against the row: on a dark
    /// row, System Settings' yellow stands out by about 11:1, but on a light one by only about 1.4:1, less than the 3:1
    /// that WCAG asks of an icon. This darker yellow has about 3.6:1 to a light row.
    private static let lightYellow = Color(.sRGB, red: 0.72, green: 0.45, blue: 0)

    var body: some View {
        if let fix = problem.fix {
            // A link, as the words name where a click leads.
            Button(action: fix) { line }
                .buttonStyle(.link)
        } else {
            line
        }
    }

    private var line: some View {
        // On the words' first baseline, where the triangle stays beside the first line of a problem that wraps.
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            triangle
                // VoiceOver reads the words alone, as the text "The file is missing." or the link "Approve in System
                // Settings…", which say by themselves that something's wrong.
                .accessibilityHidden(true)
            words
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.subheadline)
    }

    @ViewBuilder private var triangle: some View {
        let triangle = Image(systemName: "exclamationmark.triangle.fill")
        if colorScheme == .dark {
            // System Settings' yellow, which stands out from a dark row.
            triangle.symbolRenderingMode(.multicolor)
        } else {
            // The same white exclamation mark, on the darker yellow.
            triangle.symbolRenderingMode(.palette).foregroundStyle(.white, Self.lightYellow)
        }
    }

    @ViewBuilder private var words: some View {
        let words = Text(AttributedString(inlineMarkdown: problem.words))
        // A link's words keep the link's color.
        if problem.fix == nil { words.rowTextStyle(.secondary) } else { words }
    }
}

/// The button after a row's title that shows more about its setting in a popover. Resting the pointer on the button
/// shows the same words as its tooltip.
private struct InfoButton: View {
    /// The row's title. Several rows have this button, and VoiceOver can read a button's label without its row's.
    let title: String
    /// The catalog's info for the setting, which is inline Markdown.
    let info: String
    @ViewState private var isShown = false

    var body: some View {
        Button(String(bradipo: "\(title), more information"), systemImage: "info.circle") { isShown.toggle() }
            .labelStyle(.iconOnly)
            .buttonStyle(.borderless)
            // The popover says it while it's open. A tooltip is plain text.
            .help(isShown ? "" : String(words.characters))
            .popover(isPresented: $isShown, arrowEdge: .bottom) {
                Text(words)
                    // An environment variable's name is for pasting into a script.
                    .textSelection(.enabled)
                    .frame(width: 300, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(14)
            }
            // A row that's greyed out can still say what it's for.
            .environment(\.isEnabled, true)
    }

    private var words: AttributedString { AttributedString(inlineMarkdown: info) }
}

private extension AttributedString {
    /// Inline Markdown with its code marked as code, which shows in a monospaced font. Text that isn't Markdown shows
    /// as it is.
    init(inlineMarkdown text: String) {
        let inline = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        self = (try? AttributedString(markdown: text, options: inline)) ?? AttributedString(text)
    }
}

private extension View {
    /// Text of a row in `style`, or in a greyed-out row as dim as a greyed-out control's text. Controls dim
    /// themselves, but a form leaves the text beside them undimmed.
    func rowTextStyle(_ style: HierarchicalShapeStyle) -> some View {
        modifier(RowTextStyle(style: style))
    }

    /// Fades a view that doesn't dim itself while it's greyed out, such as an image or a text editor.
    func dimmedWhenDisabled() -> some View {
        modifier(DimmedWhenDisabled())
    }

    /// Marks the control of the row's setting, or of `weekday` of the working hours, as where a search result puts the
    /// keyboard. A control with `.disabled` goes after this, which then sees whether the control is greyed out.
    func takesSearchFocus(weekday: Int? = nil, typing: Bool = false) -> some View {
        modifier(SearchFocusTarget(weekday: weekday, typing: typing))
    }
}

private struct RowTextStyle: ViewModifier {
    let style: HierarchicalShapeStyle
    @Environment(\.isEnabled) private var isEnabled

    func body(content: Content) -> some View {
        content.foregroundStyle(isEnabled ? style : .tertiary)
    }
}

private struct DimmedWhenDisabled: ViewModifier {
    @Environment(\.isEnabled) private var isEnabled

    func body(content: Content) -> some View {
        content.opacity(isEnabled ? 1 : 0.4)
    }
}

/// Fires when the person comes back to a window, having perhaps changed what a row shows from outside it.
@MainActor private let windowFocus = NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)

/// Fires as bradipo quits, before AppKit closes its windows, while a row can still save what it shows.
@MainActor private let appQuits = NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)

private enum About {
    static let repository = URL(string: "https://github.com/marcoieni/bradipo")!
    static let commit = Bundle.main.object(forInfoDictionaryKey: "BradipoGitCommit") as? String
    static var version: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        // Release builds stamp the build number with the version, so only a local build shows both.
        guard let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String, build != version else {
            return version
        }
        return "\(version) (\(build))"
    }
}

/// Greys out a row that only matters while the switch saved under a key is on.
private struct DependentRow<Content: View>: View {
    let content: Content
    @AppStorage private var isOn: Bool

    init(on key: String, @ViewBuilder content: () -> Content) {
        self.content = content()
        _isOn = AppStorage(wrappedValue: false, key)
    }

    var body: some View {
        content.disabled(!isOn)
    }
}

private struct SavedToggle: View {
    let setting: Setting
    /// What the row says in place of the catalog's detail while other settings change what the switch does, such as
    /// that without the banner a break shows nothing while the glow is at 0%. The switch has it as its hint too: in the
    /// grouped form, VoiceOver reads the switch with its title alone.
    let detail: String?
    let apply: () -> Void
    @AppStorage private var isOn: Bool

    init(setting: Setting, key: String, detail: String? = nil, apply: @escaping () -> Void) {
        self.setting = setting
        self.detail = detail
        self.apply = apply
        _isOn = AppStorage(wrappedValue: false, key)
    }

    var body: some View {
        Toggle(isOn: $isOn) { RowLabel(setting, detail: detail) }
            .accessibilityHint(Text(detail ?? ""))
            .takesSearchFocus()
            .onChange(of: isOn) { apply() }
    }
}

/// A break sound's switch, with a pop-up beside it that chooses the sound and plays it.
/// A break reads both when it plays the sound, so there's nothing to apply.
private struct SoundRow: View {
    let setting: Setting
    let sound: BreakSound
    @AppStorage private var isOn: Bool
    @AppStorage private var saved: String

    init(setting: Setting, sound: BreakSound) {
        self.setting = setting
        self.sound = sound
        _isOn = AppStorage(wrappedValue: false, sound.isOnKey)
        _saved = AppStorage(wrappedValue: "", sound.fileNameKey)
    }

    var body: some View {
        LabeledContent {
            // Two rows have this pop-up, and VoiceOver can read its label without its row's.
            let label = String(bradipo: "\(setting.title()), sound")
            Picker(label, selection: Binding { sound.fileName(saved: saved) } set: { fileName in
                saved = fileName
                BreakSound.play(fileName)
            }) {
                ForEach(AlertSound.sorted(), id: \.fileName) { Text($0.title()).tag($0.fileName) }
            }
            .labelsHidden()
            .fixedSize()
            // Like the long-break rows, the choice is greyed out while it doesn't matter.
            .disabled(!isOn)
            // A form only draws a row's own toggle as a switch, and this one would otherwise be a checkbox.
            Toggle(setting.title(), isOn: $isOn)
                .toggleStyle(.switch)
                .labelsHidden()
                // A switch that isn't a row's own has no press action, so VoiceOver and other assistive apps could
                // read it but not turn it on or off.
                .accessibilityAction { isOn.toggle() }
                // Rather than the sound's pop-up, which is greyed out while the switch is off.
                .takesSearchFocus()
        } label: {
            RowLabel(setting)
        }
    }
}

/// The file that runs for a break that starts or ends: its name, a button that chooses it, and one that removes it.
/// A break reads the path when it runs the file, so there's nothing to apply.
private struct ScriptRow: View {
    let setting: Setting
    /// Empty while no file is chosen, which runs nothing.
    @AppStorage private var path: String
    /// What keeps the chosen file from running. The row says it in place of its detail, as a run that fails shows
    /// nowhere else but in the log.
    @ViewState private var problem: BreakScript.Problem?
    /// The look at the file that's under way. A later one takes its place, so that an answer that a slow disk gives
    /// late can't replace a newer one.
    @ViewState private var checking: Task<Void, Never>?

    init(setting: Setting, key: String) {
        self.setting = setting
        _path = AppStorage(wrappedValue: "", key)
    }

    var body: some View {
        LabeledContent {
            // The form moves a name that's too long to fit beside the title under it, with the buttons. The stack
            // keeps the three in a line there.
            HStack {
                if !path.isEmpty {
                    Text(URL(filePath: path).lastPathComponent)
                        .rowTextStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        // As wide as the name, up to what fits under the title. A longer name is cut short.
                        .frame(maxWidth: 300)
                        .fixedSize()
                        .help(path)
                }
                // VoiceOver can read the button without its row. Voice Control can also use its visible name.
                let chooseTitle = String(bradipo: "Choose…")
                let chooseFile = String(bradipo: "\(setting.title()), choose a file")
                Button(chooseTitle, action: choose)
                    .accessibilityLabel(chooseFile)
                    .accessibilityInputLabels([Text(verbatim: chooseTitle), Text(verbatim: chooseFile)])
                    .takesSearchFocus()
                if !path.isEmpty {
                    Button(String(bradipo: "\(setting.title()), remove the file"), systemImage: "minus.circle") {
                        path = ""
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .help(String(bradipo: "Remove the file"))
                }
            }
        } label: {
            RowLabel(setting, problem: problem.map { RowLabel.Problem($0.words()) })
        }
        .onAppear(perform: check)
        // The file can change while the window is in the background, such as with `chmod +x` in Terminal.
        .onReceive(windowFocus) { _ in check() }
        .onChange(of: path) {
            // What kept the last file from running says nothing about this one, which is yet to be looked at.
            problem = nil
            check()
        }
    }

    /// Any file can be chosen, also one that isn't executable yet, which the row then says.
    private func choose() {
        let panel = NSOpenPanel()
        panel.message = setting.title()
        panel.prompt = String(bradipo: "Choose")
        // An app is a folder that the panel would offer as a file, and nothing can run one. Scripts and programs
        // are data, which an app isn't, so this greys apps out.
        panel.allowedContentTypes = [.data]
        NSApp.activate()
        if panel.runModal() == .OK, let file = panel.url { path = file.path }
    }

    /// Looks at the file off the main thread, as a disk can be slow to answer. A network share that has dropped out
    /// would otherwise hang Settings each time its window gets the keyboard, also for someone who comes to remove
    /// the file.
    private func check() {
        checking?.cancel()
        let checked = path
        guard !checked.isEmpty else { return }
        checking = Task {
            // Not in a detached task: a look that such a share holds up keeps its thread, and Swift's tasks share
            // a few threads that no others join, so a few looks would hold up the app's other tasks, such as an
            // update that's installing. A dispatch queue adds a thread when one is held up, up to some dozens.
            let found = await withCheckedContinuation { answer in
                DispatchQueue.global(qos: .userInitiated).async {
                    answer.resume(returning: BreakScript.problem(atPath: checked))
                }
            }
            // A later look cancelled this one, as did another file in the row, or none.
            if !Task.isCancelled { problem = found }
        }
    }
}

/// The shortcut that runs for a break that starts or ends, chosen in a pop-up of the shortcuts in the Shortcuts app.
/// A break reads the identifier when it runs the shortcut, so there's nothing to apply.
private struct ShortcutRow: View {
    let setting: Setting
    /// Empty while no shortcut is chosen, which runs nothing.
    @AppStorage private var identifier: String
    /// The chosen shortcut's name when it was last listed. The pop-up shows the shortcut by it until the list arrives,
    /// and once the shortcut has been deleted.
    @AppStorage private var name: String

    init(setting: Setting, key: String, nameKey: String) {
        self.setting = setting
        _identifier = AppStorage(wrappedValue: "", key)
        _name = AppStorage(wrappedValue: "", nameKey)
    }

    var body: some View {
        let listed = shortcutLibrary.shortcuts
        let chosen = listed?.first { $0.identifier == identifier }
        // Only a list can tell that the shortcut is gone.
        let isMissing = listed != nil && !identifier.isEmpty && chosen == nil
        LabeledContent {
            // Two rows have this pop-up, and VoiceOver can read its label without its row's.
            Picker(String(bradipo: "\(setting.title()), shortcut"),
                   selection: Binding { identifier } set: { choose($0, from: listed) }) {
                Text(String(bradipo: "None")).tag("")
                // The chosen shortcut while the list is on its way, or once it's gone from the list. By its identifier
                // if it was chosen without a name, such as by another app, so that the item isn't blank.
                if !identifier.isEmpty && chosen == nil { Text(name.isEmpty ? identifier : name).tag(identifier) }
                if let listed, !listed.isEmpty {
                    Divider()
                    ForEach(listed, id: \.identifier) { Text($0.name).tag($0.identifier) }
                }
            }
            .labelsHidden()
            // As wide as the chosen shortcut's name, up to what fits under the title, where the form moves a long
            // one. A longer name is cut short.
            .frame(maxWidth: 300)
            .fixedSize()
            .takesSearchFocus()
        } label: {
            RowLabel(setting, problem: isMissing ? RowLabel.Problem(String(bradipo: "The shortcut is missing.")) : nil)
        }
        .onAppear(perform: shortcutLibrary.refresh)
        // A shortcut can be made, renamed or deleted in the Shortcuts app while the window is in the background.
        .onReceive(windowFocus) { _ in shortcutLibrary.refresh() }
        // A renamed shortcut stays chosen, and the row keeps its new name, to show it by once it's deleted. That's
        // also as the row appears, as the list that both rows share may have caught up with a rename while the row was
        // off screen.
        .onChange(of: chosen?.name, initial: true) {
            if let listedName = chosen?.name { name = listedName }
        }
    }

    /// Picking the shortcut that's already chosen changes nothing. That keeps the name of one that's gone from the
    /// list, which it would otherwise lose, as the list no longer has it.
    private func choose(_ chosen: String, from listed: [BreakShortcut.Shortcut]?) {
        guard chosen != identifier else { return }
        identifier = chosen
        name = listed?.first { $0.identifier == chosen }?.name ?? ""
    }
}

/// The shortcuts in the Shortcuts app, which both shortcut rows choose from. The rows share them, so that coming back
/// to the window lists the shortcuts once rather than once for each row.
@MainActor @Observable
private final class ShortcutLibrary {
    /// Nil until a list arrives, and after one fails, as then nothing says which shortcuts exist.
    private(set) var shortcuts: [BreakShortcut.Shortcut]?
    /// How many refreshes have been asked for, which the list under way compares with how many it has covered.
    @ObservationIgnored private var refreshes = 0
    /// A list is under way, which a refresh leaves to cover it rather than start another.
    @ObservationIgnored private var isListing = false

    /// Lists the shortcuts again off the main thread, so that a `shortcuts` command that's slow to answer can't hang
    /// Settings.
    ///
    /// The two rows refresh together, and one list covers both. A refresh that comes while the command runs has the
    /// shortcuts listed once more after it, as the command may have missed a change made in the Shortcuts app since it
    /// started, such as a rename. Dropped, the refresh would leave a list from before the change until the window next
    /// comes back.
    func refresh() {
        refreshes += 1
        guard !isListing else { return }
        isListing = true
        Task {
            var covered = 0
            while covered != refreshes {
                // The task starts after the turn of the main thread that refreshed, so the refreshes made in that same
                // turn, such as the other row's, are counted by now, and this list covers them.
                covered = refreshes
                // Not in a detached task, for the reason that `ScriptRow` doesn't look at its file in one: a command
                // that's slow to answer keeps its thread. Nor on a dispatch queue, whose thread could be long in
                // coming if other work occupies its threads. Only one list runs at a time, so it's one thread at most.
                let result = await withCheckedContinuation { answer in
                    let listing = Thread { answer.resume(returning: Result { try BreakShortcut.list() }) }
                    listing.qualityOfService = .userInitiated
                    listing.start()
                }
                switch result {
                case .success(let listed):
                    shortcuts = listed
                case .failure(let error):
                    shortcuts = nil
                    Logger.shortcuts.error("""
                        Couldn't list the shortcuts: \(error.localizedDescription, privacy: .public)
                        """)
                }
            }
            isListing = false
        }
    }
}

@MainActor private let shortcutLibrary = ShortcutLibrary()

/// A pop-up of preset lengths, with fields beside it to type any other length. A length that can be off has an Off
/// item first, which saves 0.
struct DurationPicker: View {
    /// Stands for the Custom item, since no length is negative.
    private static let custom = -1
    let setting: Setting
    let presets: [Int]
    let canBeOff: Bool
    /// A line under the catalog's detail about the length saved, such as the longest a snooze lasts while the work
    /// interval is shorter. The pop-up has it as its hint too: VoiceOver can reach the pop-up without the row's text,
    /// such as from a search.
    let note: String?
    let apply: () -> Void
    @AppStorage private var saved: Int
    /// Shows the fields from choosing Custom until Return or leaving them saves the length in them. Choosing a preset
    /// or pressing Esc puts them away without saving it, and so does leaving them with text that isn't a length.
    /// Return on such text keeps them open.
    @ViewState private var isEditing = false
    /// What the fields show, kept as the text typed, so the length is read from both fields at once when it's saved.
    @ViewState private var draft = DurationDraft(0)
    /// The text Return turned away, so the row says what to enter while the fields still show it.
    @ViewState private var rejected: DurationDraft?
    @FocusState private var focus: Field?
    private var seconds: Int { ScheduleLimits.seconds(saved, canBeOff: canBeOff) }
    /// The presets, with a saved length that isn't one among them, so the pop-up shows what's saved. Off, at 0, has
    /// an item of its own.
    private var lengths: [Int] {
        seconds == 0 || presets.contains(seconds) ? presets : (presets + [seconds]).sorted()
    }
    /// What to enter, while the fields show text that Return turned away. The row says it in place of its detail, as
    /// a hint rather than as a `RowLabel.Problem`. It comes right after Return, beside the fields, and VoiceOver
    /// announces it, so it's hard to miss. A problem's triangle would widen the line, and where that moved the fields
    /// under the title, the field being typed in would jump as Return is pressed.
    private var problem: String? { isEditing && rejected == draft ? draft.problem : nil }
    /// The note, unless the row says what to enter in its place. The pop-up's hint goes with what the row shows.
    private var shownNote: String? { problem == nil ? note : nil }

    private enum Field { case minutes, seconds }

    /// `editing` shows the fields from the start, with that text in them, as if Custom had been chosen. Only tests pass
    /// it: they can't choose Custom, because the pop-up's menu stops the main run loop as it closes, which ends the
    /// test run.
    init(setting: Setting, key: String, presets: [Int], canBeOff: Bool = false, note: String? = nil,
         editing: DurationDraft? = nil, apply: @escaping () -> Void) {
        self.setting = setting
        self.presets = presets
        self.canBeOff = canBeOff
        self.note = note
        self.apply = apply
        _saved = AppStorage(wrappedValue: 0, key)
        if let editing {
            _isEditing = ViewState(initialValue: true)
            _draft = ViewState(initialValue: editing)
        }
    }

    var body: some View {
        LabeledContent {
            HStack {
                if isEditing {
                    HStack(spacing: 4) {
                        // Several rows have these fields, and VoiceOver can read a field's label without its row's.
                        field(String(bradipo: "\(setting.title()), minutes"), text: $draft.minutes, focus: .minutes)
                        unit(String(bradipo: "min"))
                        field(String(bradipo: "\(setting.title()), seconds"), text: $draft.seconds, focus: .seconds)
                        unit(String(bradipo: "sec"))
                    }
                    // onAppear runs before the fields are in the window. Asking for the keyboard then can leave it
                    // nowhere, such as after closing the window mid-edit and opening it again, so it's asked for
                    // once they're in the window.
                    .onAppear { DispatchQueue.main.async { focus = .minutes } }
                    // Esc puts the fields away without saving them, instead of ending a search in the sidebar.
                    .onExitCommand { isEditing = false }
                }
                Picker(setting.title(), selection: Binding { isEditing ? Self.custom : seconds } set: { choose($0) }) {
                    if canBeOff {
                        Text(String(bradipo: "Off")).tag(0)
                        Divider()
                    }
                    ForEach(lengths, id: \.self) { Text(DurationDraft.title($0)).tag($0) }
                    Divider()
                    Text(String(bradipo: "Custom")).tag(Self.custom)
                }
                .labelsHidden()
                .fixedSize()
                .accessibilityHint(Text(shownNote ?? ""))
                .takesSearchFocus()
            }
            // A row's title and the space around the rows don't take the keyboard, so a click there would
            // leave the fields editing. A click on the units, between the fields or on this pop-up keeps editing.
            .background {
                if isEditing { ClickOutside { commit() }.accessibilityHidden(true) }
            }
        } label: {
            RowLabel(setting, detail: problem ?? shownNote.map {
                [setting.detail(), $0].compactMap(\.self).joined(separator: "\n")
            })
        }
        // Moving between the two fields keeps editing the same length, so only leaving both saves it.
        .onChange(of: focus) {
            if focus == nil { commit() }
        }
        // The click watcher saves before a click on another section swaps the form. This saves an edit that's
        // still open if the row goes away some other way.
        .onDisappear { commit() }
        // This saves it as bradipo quits, however it quits: from its menu, with Command-Q in Settings, or with an
        // AppleScript quit. AppKit closes Settings as bradipo quits, but the keyboard leaving the fields then only
        // asks SwiftUI to save in a later update, which never comes. The edit ends first, so that digits an input
        // method is still composing go into the field. The length isn't applied: applying it ticks the timer, which
        // could start a break that's due, and run its script, just as bradipo goes.
        .onReceive(appQuits) { _ in
            NSApp.windows.first { $0 is SettingsWindow }?.makeFirstResponder(nil)
            commit(applying: false)
        }
    }

    /// A grouped form draws a text field without a border, which wouldn't look like it takes typing.
    private func field(_ title: String, text: Binding<String>, focus field: Field) -> some View {
        TextField(title, text: text, prompt: Text("0"))
            .textFieldStyle(.roundedBorder)
            .multilineTextAlignment(.trailing)
            .labelsHidden()
            .frame(width: 40)
            .focused($focus, equals: field)
            .onSubmit(submit)
    }

    private func unit(_ text: String) -> some View {
        Text(text)
            .foregroundStyle(.secondary)
            // A click on a unit takes the keyboard from the fields without putting it anywhere, which would
            // save the length as if the click were outside them.
            .allowsHitTesting(false)
    }

    private func choose(_ value: Int) {
        if value == Self.custom {
            // Choosing Custom again while typing keeps what's typed.
            if !isEditing {
                draft = DurationDraft(seconds)
                rejected = nil
                isEditing = true
            }
        } else {
            // The fields keep the keyboard while the pop-up is open. Putting them away first means they don't
            // save their edit as they lose it, so only the preset is saved.
            isEditing = false
            save(value)
        }
    }

    /// Return saves a length. On text that isn't one, it keeps the fields open and says what to type, also to
    /// VoiceOver, which reads a field without its row's detail. Each press says it again.
    private func submit() {
        guard let problem = draft.problem else {
            commit()
            return
        }
        rejected = draft
        NSApp.announce(problem)
    }

    /// Saves what the fields ask for and puts them away. Leaving them with text that isn't a length keeps the saved
    /// one, as Esc does, instead of holding the fields open as Return does: they can't stay once the row goes away or
    /// another section shows, and holding them after a click elsewhere would trap the keyboard.
    private func commit(applying: Bool = true) {
        guard isEditing else { return }
        isEditing = false
        save(draft.duration ?? seconds, applying: applying)
    }

    private func save(_ value: Int, applying: Bool = true) {
        // Leaving the fields without changing the length, or choosing the preset that's saved,
        // shouldn't touch the timer.
        guard value != seconds else { return }
        saved = value
        if applying { apply() }
    }
}

/// Only snoozes and grace periods depend on the work interval, so only their pop-ups watch it for changes.
private struct BreakDelayPicker: View {
    let setting: Setting
    let key: String
    let apply: () -> Void
    @AppStorage private var saved: Int
    @AppStorage(DefaultsKey.workSeconds) private var work = 0

    init(setting: Setting, key: String, apply: @escaping () -> Void) {
        self.setting = setting
        self.key = key
        self.apply = apply
        _saved = AppStorage(wrappedValue: 0, key)
    }

    var body: some View {
        let isSnooze = setting == .snoozeLength
        let length = ScheduleLimits.seconds(saved, canBeOff: !isSnooze)
        DurationPicker(setting: setting, key: key,
                       presets: isSnooze ? BreakTimer.snoozePresets.map { Int($0) } : [5, 10, 20, 30, 60],
                       canBeOff: !isSnooze,
                       note: setting.delayNote(for: TimeInterval(length),
                                               workDuration: TimeInterval(ScheduleLimits.seconds(work))),
                       apply: apply)
    }
}

/// Calls its action on a click in its window outside its frame. It watches clicks before they're delivered,
/// so it hears them even where nothing takes the click.
private struct ClickOutside: NSViewRepresentable {
    let perform: () -> Void

    func makeNSView(context: Context) -> Watcher {
        Watcher()
    }

    func updateNSView(_ view: Watcher, context: Context) {
        view.perform = perform
    }

    final class Watcher: NSView {
        var perform: () -> Void = {}
        private var monitor: Any?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = nil
            guard window != nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown) { [weak self] event in
                if let self, event.window === self.window,
                   !self.bounds.contains(self.convert(event.locationInWindow, from: nil)) {
                    self.perform()
                }
                return event
            }
        }

        /// Clicks go on to the pop-up and fields in front of it.
        override func hitTest(_ point: NSPoint) -> NSView? {
            nil
        }
    }
}

private struct ShortBreakCount: View {
    let apply: () -> Void
    @AppStorage(DefaultsKey.shortBreaksBeforeLongBreak) private var saved = 0
    @Environment(\.locale) private var locale
    @FocusState private var editing: Bool

    var body: some View {
        let count = Binding { ScheduleLimits.shortBreaks(saved) } set: { saved = ScheduleLimits.shortBreaks($0) }
        LabeledContent {
            // The field takes any count at once, where the stepper needs a click for each step. Unlike `Text`, a
            // field reads and writes its value in the locale of its format, not the view's, so the format takes the
            // view's: the person's own, in which "1.000" can be one thousand.
            TextField(Setting.longBreakFrequency.title(), value: count, format: .number.locale(locale))
                .textFieldStyle(.roundedBorder)
                .labelsHidden()
                .multilineTextAlignment(.trailing)
                .frame(width: 56)
                .focused($editing)
                .takesSearchFocus(typing: true)
                // Ending the edit makes the field show the saved count after an entry such as 0.
                .onSubmit { editing = false }
            Stepper(Setting.longBreakFrequency.title(), value: count, in: 1...Int.max).labelsHidden()
        } label: {
            RowLabel(.longBreakFrequency)
        }
        .onChange(of: saved) { apply() }
    }
}

/// The title of the hours, and a row under it for each day of the week, in the order weeks start in the person's
/// region, with the day's blocks of working hours, or Day off, or when the hours of the day before end.
private struct WorkingWeek: View {
    let apply: () -> Void
    @AppStorage(DefaultsKey.workingHours) private var week = WorkingHours.default
    @Environment(\.calendar) private var calendar

    var body: some View {
        // The title watches the hours for the whole week, as a modifier on the week would go to each of its rows.
        RowLabel(.workingHours)
            .frame(maxWidth: .infinity, alignment: .leading)
            .onChange(of: week) { apply() }
        // The calendar only orders the days. Their names are in the language of bradipo's text, with a capital where
        // the language starts a row with one, as in Italian's "Lunedì", but not in a sentence.
        let names = calendar.weekdayNames()
        let titles = calendar.weekdayNames(context: .listItem)
        ForEach(calendar.weekdaysInOrder, id: \.self) { weekday in
            LabeledContent {
                blocks(on: weekday, named: names[weekday - 1])
            } label: {
                RowLabel(title: titles[weekday - 1], detail: nil)
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.borderless)
            .containerValue(\.weekday, weekday)
        }
    }

    @ViewBuilder private func blocks(on weekday: Int, named day: String) -> some View {
        let blocks = week[weekday: weekday]
        let add = Button(String(bradipo: "Add hours to \(day)"), systemImage: "plus.circle") {
            // The new block follows the end of the day's last one, which a picker may still be editing.
            endTimeEdit()
            week.addBlock(on: weekday)
        }
        .help(String(bradipo: "Add hours"))
        if blocks.isEmpty {
            // Day off would be wrong where the blocks of the day before run into the day. A row with blocks lists only
            // those that start on its day, and doesn't repeat the day before's: a block that runs into the next day
            // says so under its times.
            Text(week.dayWithoutBlocksText(on: weekday)).rowTextStyle(.secondary)
            add.takesSearchFocus(weekday: weekday)
        } else {
            // Columns keep the remove buttons in line, as only the last block has an add button beside it, and put
            // a block's detail under its times.
            Grid(alignment: .trailing, verticalSpacing: 6) {
                ForEach(blocks.indices, id: \.self) { index in
                    let block = blocks[index]
                    // VoiceOver can read a control's label without its row's. A block's place tells apart blocks with
                    // the same hours, and stays the same while its times change.
                    let number = index + 1
                    GridRow {
                        let start = TimeOfDayPicker(title: String(bradipo: "\(day), block \(number: number), start"),
                                                    minutes: time(\.start, of: index, on: weekday))
                        // A search for the day goes to its first time.
                        if index == 0 { start.takesSearchFocus(weekday: weekday, typing: true) } else { start }
                        Text(String(bradipo: "to")).rowTextStyle(.secondary)
                        TimeOfDayPicker(title: String(bradipo: "\(day), block \(number: number), end"),
                                        minutes: time(\.end, of: index, on: weekday))
                        Button(String(bradipo: "Remove \(day) block \(number: number)"), systemImage: "minus.circle") {
                            remove(index, on: weekday)
                        }
                        .help(String(bradipo: "Remove these hours"))
                        .disabled(!week.canRemoveBlock)
                        if index == blocks.count - 1 { add }
                    }
                    if let detail = Self.detail(block) {
                        GridRow {
                            Text(detail)
                                .font(.subheadline)
                                .rowTextStyle(.secondary)
                                .gridCellColumns(3)
                        }
                    }
                }
            }
        }
    }

    private static func detail(_ block: WorkingHours.Block) -> String? {
        block.start == block.end ? String(bradipo: "Lasts 24 hours.")
            : block.end < block.start ? String(bradipo: "Ends the next day.") : nil
    }

    /// A time of a block, which can go away while its picker still has the keyboard.
    private func time(_ time: WritableKeyPath<WorkingHours.Block, Int>, of index: Int, on weekday: Int) -> Binding<Int> {
        Binding {
            week[weekday: weekday].indices.contains(index) ? week[weekday: weekday][index][keyPath: time] : 0
        } set: { minutes in
            if week[weekday: weekday].indices.contains(index) { week[weekday: weekday][index][keyPath: time] = minutes }
        }
    }

    private func remove(_ index: Int, on weekday: Int) {
        // The pickers go by their block's place in the day, so one that kept the keyboard would go on to edit the
        // block after it.
        endTimeEdit()
        week.removeBlock(at: index, on: weekday)
    }

    /// Ends the edit of the time picker that has the keyboard in Settings, which saves its time, and leaves the
    /// keyboard nowhere. A picker edits its text without a field editor, so it has the keyboard itself. Anywhere else,
    /// such as on the button clicked, the keyboard stays. Settings needn't be the key window: a Command-click on a
    /// button in an inactive window leaves it inactive, with its picker still editing.
    private func endTimeEdit() {
        if let window = NSApp.windows.first(where: { $0 is SettingsWindow }), window.firstResponder is NSDatePicker {
            window.makeFirstResponder(nil)
        }
    }
}

/// A time of day in minutes after midnight. The picker shows it on a day in GMT, which never changes its clocks,
/// so it can't land on a time that the local clocks skip today.
///
/// It's AppKit's picker, set up like the one SwiftUI's `DatePicker` wraps, without its stepper in the accessibility tree
/// (see `StepperlessDatePicker`). SwiftUI's picker leaves the stepper in, without a label, and doesn't give access to it.
private struct TimeOfDayPicker: NSViewRepresentable {
    private static let calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }()
    let title: String
    @Binding var minutes: Int

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> NSDatePicker {
        let picker = StepperlessDatePicker()
        picker.datePickerElements = .hourMinute
        picker.timeZone = .gmt
        // As wide as its time, rather than as wide as the row lets it be.
        picker.setContentHuggingPriority(.defaultHigh, for: .horizontal)
        picker.target = context.coordinator
        picker.action = #selector(Coordinator.dateChanged(_:))
        return picker
    }

    func updateNSView(_ picker: NSDatePicker, context: Context) {
        context.coordinator.parent = self
        // Follows the view's locale, as SwiftUI's own picker does. Settings gives its views the person's own, so a
        // time has their 12- or 24-hour clock, as in the menu. Without it, AppKit's picker would take
        // `Locale.current`, bradipo's language in the person's region, which can have another clock (see
        // `Locale.own`).
        let locale = context.environment.locale
        if picker.locale != locale { picker.locale = locale }
        picker.isEnabled = context.environment.isEnabled
        let date = Date(timeIntervalSinceReferenceDate: TimeInterval(minutes * 60))
        if picker.dateValue != date { picker.dateValue = date }
        // The title can change while the picker stays, so it's labeled on each update.
        picker.setAccessibilityLabel(title)
    }

    @MainActor
    final class Coordinator: NSObject {
        var parent: TimeOfDayPicker

        init(_ parent: TimeOfDayPicker) {
            self.parent = parent
        }

        @objc func dateChanged(_ picker: NSDatePicker) {
            let time = TimeOfDayPicker.calendar.dateComponents([.hour, .minute], from: picker.dateValue)
            parent.minutes = (time.hour ?? 0) * 60 + (time.minute ?? 0)
        }
    }
}

/// Shows a preview of a break, and ends the preview on screen. A break on screen already shows what a preview would,
/// and takes its place, so the button waits for it to end.
///
/// Going to another section, as a search can, leaves the preview on screen, unlike the glow's preview, so that its
/// banner shows what a change there does, such as to the snooze length. Closing Settings ends it, which the window
/// does whatever section it shows: with the banner off, nothing would be left on screen to end it from. The banner
/// floats above the window, so dragging it into place, which much of a preview is for, doesn't need the window gone.
private struct PreviewBreak: View {
    let overlay: BreakOverlay

    var body: some View {
        let breakScreen = overlay.breakScreen
        LabeledContent {
            Button(breakScreen.showing == .preview ? String(bradipo: "End Preview") : String(bradipo: "Preview")) {
                if breakScreen.showing == .preview { overlay.endBreakPreview() } else { overlay.startBreakPreview() }
            }
            .takesSearchFocus()
            .disabled(breakScreen.showing == .break)
        } label: {
            RowLabel(.previewBreak)
        }
    }
}

private struct BannerReset: View {
    let host: SettingsHost
    @ViewState private var canReset = false

    var body: some View {
        LabeledContent {
            Button(String(bradipo: "Reset on All Displays"), action: host.overlay.resetBanners)
                .takesSearchFocus()
                .disabled(!canReset)
        } label: {
            RowLabel(.bannerPlacement)
        }
        .onAppear(perform: refresh)
        // A banner can be dragged during a break while this window stays in front.
        .onReceive(NotificationCenter.default.publisher(for: .bannerPlacementChanged)) { _ in refresh() }
    }

    private func refresh() {
        canReset = BreakCardPlacement.canReset()
    }
}

/// The long breaks' phrases, which, like the other long-break rows, don't matter while there are no long breaks. Every
/// other row that greys out sits under the switch it waits for, but the long breaks' is in another section, out of
/// sight, so the row says where it is, as a link to it. It says so only while the long breaks alone grey the list out:
/// while the banner is off too, the banner's switch at the top of the section says why, as it does for the short
/// breaks' phrases, and turning on long breaks alone wouldn't let anyone edit them.
private struct LongBreakPhrases: View {
    let setting: Setting
    @AppStorage(DefaultsKey.longBreaksEnabled) private var longBreaks = false
    /// Whether the banner is on, as the list waits for it too.
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        let link = RowLabel.SettingLink(words: Setting.longBreakPhrasesOffDetail(),
                                        place: .init(section: Setting.longBreaks.section, setting: .longBreaks))
        PhrasesEditor(setting: setting, kind: .long, offSwitch: isEnabled && !longBreaks ? link : nil)
            .disabled(!longBreaks)
    }
}

/// The phrases the banner can show for a kind of break, typed one on each line.
/// A break reads them as it starts, so there's nothing to apply.
private struct PhrasesEditor: View {
    /// How many lines show. Even an empty list has room enough to be plainly a place to type, and a long one
    /// scrolls instead of making the section endless.
    private static let lines = 4...10
    private static let lineHeight = NSLayoutManager().defaultLineHeight(for: .preferredFont(forTextStyle: .body))

    let setting: Setting
    let kind: BreakKind
    /// What the row says in place of the catalog's detail while a switch in another section greys the list out: a link
    /// to the switch. The list has its words as its hint too, as VoiceOver reads the list with its title alone.
    let offSwitch: RowLabel.SettingLink?
    @AppStorage private var saved: String
    @Environment(\.undoManager) private var undoManager
    @Environment(\.searchFocus) private var searchFocus
    @Environment(\.isEnabled) private var isEnabled

    init(setting: Setting, kind: BreakKind, offSwitch: RowLabel.SettingLink? = nil) {
        self.setting = setting
        self.kind = kind
        self.offSwitch = offSwitch
        _saved = AppStorage(wrappedValue: "", kind.phrasesKey)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // The button is at the end of the title's line, as on the other rows with one, and the form moves it under
            // the title where a translation leaves no room beside it.
            LabeledContent {
                // Both lists have the button, so the label says which one it restores, as VoiceOver can read it
                // without its row. Voice Control can also use what the button shows.
                let restoreTitle = String(bradipo: "Restore Default")
                let restoreList = String(bradipo: "\(setting.title()), restore the defaults")
                Button(restoreTitle, action: restore)
                    .accessibilityLabel(restoreList)
                    .accessibilityInputLabels([Text(verbatim: restoreTitle), Text(verbatim: restoreList)])
                    // The row updates with each change of the saved list, which is what this reads.
                    .disabled(!DefaultsKey.hasCustomPhrases(for: kind))
            } label: {
                RowLabel(setting, link: offSwitch)
            }
            phrases
                // A list without a phrase shows what the banner says then, as a field's placeholder does. Blank
                // lines left over from deleting the phrases don't hide it, since they aren't phrases either.
                .overlay(alignment: .topLeading) {
                    if !BreakPhrases.hasPhrase(saved) {
                        Text(kind.title())
                            .foregroundStyle(.tertiary)
                            // A text view starts its lines this far in.
                            .padding(.leading, 5)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
                // Unlike a text field, a text view doesn't dim what it shows while it's greyed out.
                .dimmedWhenDisabled()
                // A text view draws a plain rectangle that starts its text at the top edge, so the list gets the
                // rounded border of a text field.
                .scrollContentBackground(.hidden)
                .frame(height: height)
                .padding(.horizontal, 3)
                .padding(.vertical, 5)
                .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                .overlay { RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(.separator) }
        }
        // Typing back the original phrases leaves nothing saved, so they go on following the app's language. It's
        // here rather than on the editor, as a greyed-out list's phrases can change too, as with Undo.
        .onChange(of: saved) { DefaultsKey.forgetDefaultPhrases(for: kind) }
    }

    /// The editor, or while the list is greyed out, its phrases alone. Greyed out, the editor would still be editable,
    /// and Tab would still reach it, as `.disabled` leaves its text view in the window's key view loop: what someone
    /// typed there would be saved. Should the list grey out with the keyboard in it, the keyboard leaves with the
    /// editor.
    @ViewBuilder private var phrases: some View {
        if isEnabled {
            editor
        } else {
            GreyedOutPhrases(text: saved, label: setting.title(), hint: offSwitch?.words ?? "")
        }
    }

    private var editor: some View {
        TextEditor(text: $saved)
            .font(.body)
            .takesSearchFocus(typing: true)
            .accessibilityLabel(setting.title())
            .accessibilityHint(Text(offSwitch?.words ?? ""))
            // A phrase takes one line, where a tab has no use, so Tab and Shift-Tab move to the next and the
            // previous control as in a text field, rather than only Control-Tab. Shift-Tab arrives as a backtab.
            .onKeyPress(keys: [.tab, KeyEquivalent("\u{19}")]) { press in
                // The key comes here before an input method, which can use Tab while it's composing text, as to
                // pick a candidate. Option-Tab still types a tab, and Control-Tab moves on by itself.
                guard (NSApp.keyWindow?.firstResponder as? NSTextView)?.hasMarkedText() != true,
                      press.modifiers.isDisjoint(with: [.option, .control, .command]) else { return .ignored }
                if press.modifiers.contains(.shift) {
                    NSApp.keyWindow?.selectPreviousKeyView(nil)
                } else {
                    NSApp.keyWindow?.selectNextKeyView(nil)
                }
                return .handled
            }
    }

    /// Brings back the original phrases, which ⌘Z undoes. The keyboard goes to the list, where ⌘Z reaches the window's
    /// undo manager at once, and someone can go on to edit the phrases. It may still be in the search field, where a
    /// search typed to find the list leaves it until a result is chosen, and where ⌘Z would undo the search first, as
    /// the field keeps its own steps. With keyboard navigation on, it can be on the button, which greys out under it as
    /// the phrases come back.
    private func restore() {
        DefaultsKey.restorePhrases(for: kind, undoManager: undoManager)
        searchFocus?.focus.wrappedValue = searchFocus?.place
    }

    /// Tall enough for every line typed, up to the most that show, so no phrase hides below the ones in view while
    /// the scroll bars are out of sight. A phrase that wraps takes more than one line, and can still make it scroll.
    private var height: CGFloat {
        var typed = 1
        for character in saved where character.isNewline {
            typed += 1
            if typed == Self.lines.upperBound { break }
        }
        return CGFloat(max(typed, Self.lines.lowerBound)) * Self.lineHeight
    }
}

/// A greyed-out list's phrases, laid out as the editor lays them out, with each line on its own side, as Arabic on the
/// right. The text view can't be edited or selected, which keeps it out of the window's key view loop, so Tab passes
/// over it and nothing typed lands there.
private struct GreyedOutPhrases: NSViewRepresentable {
    let text: String
    /// What VoiceOver reads the list with, as it does the editor's: the list's title, and the row's hint.
    let label: String
    let hint: String

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSTextView.scrollableTextView()
        scrollView.drawsBackground = false
        guard let textView = scrollView.documentView as? NSTextView else { return scrollView }
        textView.isEditable = false
        textView.isSelectable = false
        textView.isRichText = false
        textView.drawsBackground = false
        // The editor's font and color, which the row's dimming then fades.
        textView.font = .preferredFont(forTextStyle: .body)
        textView.textColor = .textColor
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? NSTextView else { return }
        if textView.string != text { textView.string = text }
        // On the text view, as SwiftUI puts the editor's, rather than with SwiftUI on the scroll view around it.
        textView.setAccessibilityLabel(label)
        textView.setAccessibilityHelp(hint)
    }
}

private struct AccentPicker: View {
    let overlay: BreakOverlay
    @AppStorage(DefaultsKey.accentColor) private var accent = BreakAccent.mistBlue

    var body: some View {
        LabeledContent {
            // The lists of phrases above have a button that says the same, so the label names the color, as VoiceOver
            // can read it without its row. Voice Control can also use what the button shows.
            let restoreTitle = String(bradipo: "Restore Default")
            let restoreColor = String(bradipo: "\(Setting.accentColor.title()), restore the default")
            Button(restoreTitle) { setAccent(.mistBlue) }
                .accessibilityLabel(restoreColor)
                .accessibilityInputLabels([Text(verbatim: restoreTitle), Text(verbatim: restoreColor)])
                .disabled(accent == .mistBlue)
            ColorPicker(Setting.accentColor.title(), selection: Binding { accent.glow } set: { color in
                if let color = BreakAccent(color: NSColor(color)) { setAccent(color) }
            }, supportsOpacity: false)
            .labelsHidden()
            .takesSearchFocus()
            // Choosing another section takes the well out of the window. Closing Settings leaves it there, so the
            // window closes the panel itself.
            .onDisappear(perform: NSColorPanel.closeIfCreated)
        } label: {
            RowLabel(.accentColor)
        }
        .endsGlowPreview(of: overlay)
    }

    /// Saves a color chosen in the well, in the Colors panel or with the button, and previews the glow in it, as the
    /// slider below previews its intensity. At 0% there's no glow to show. A color saved some other way, such as by
    /// Restore Defaults, shows no preview.
    private func setAccent(_ color: BreakAccent) {
        guard color != accent else { return }
        accent = color
        overlay.previewGlowBriefly()
    }
}

private struct GlowSlider: View {
    let overlay: BreakOverlay

    var body: some View {
        let percent = Text(overlay.intensity.value, format: .percent.precision(.fractionLength(0)))
        LabeledContent {
            Slider(value: Binding(get: { overlay.intensity.value }, set: adjust)) {
                Text(Setting.glowIntensity.title())
            } onEditingChanged: { editing in
                // Accessibility adjustments can also send both editing callbacks in one turn.
                overlay.setGlowPreview(editing && NSEvent.pressedMouseButtons & 1 != 0)
            }
            .labelsHidden()
            .accessibilityValue(percent)
            .frame(width: 150)
            .takesSearchFocus()
            percent
                .monospacedDigit()
                .frame(width: 40, alignment: .trailing)
                .accessibilityHidden(true)
        } label: {
            RowLabel(.glowIntensity)
        }
        .endsGlowPreview(of: overlay)
    }

    private func adjust(_ value: Double) {
        overlay.setGlowIntensity(value)
        overlay.previewGlowBriefly()
    }
}

private extension View {
    /// Ends the glow's preview as the row leaves the window, as when Settings shows another section, and as Settings
    /// closes, which keeps its form alive for the next time it opens.
    func endsGlowPreview(of overlay: BreakOverlay) -> some View {
        onDisappear(perform: overlay.endGlowPreview)
            .onReceive(NotificationCenter.default.publisher(for: NSWindow.willCloseNotification)) { event in
                if event.object is SettingsWindow { overlay.endGlowPreview() }
            }
    }
}

/// The apps that hold breaks, then the other open apps. The switch above them decides when they hold breaks, which the
/// row says. An app inside another, such as Simulator inside Xcode, is in front and open as itself, so choosing it on
/// disk adds it.
private struct AppsHoldingBreaks: View {
    let chosen: Binding<[String: String]>
    @AppStorage(DefaultsKey.holdBreaksWhileAppsAreOpen) private var whileOpen = false

    var body: some View {
        AppList(setting: .appsHoldingBreaks, detail: whileOpen ? Setting.appsHoldingBreaksWhileOpenDetail() : nil,
                chosen: chosen, readCandidates: ActivityMonitor.openApps)
    }
}

/// The chosen apps and the ones to choose from, each with a switch that chooses it, and a button that chooses apps on
/// disk. A greyed-out list reads no apps to choose from, as none of them could be chosen, so it doesn't say there are
/// none either.
struct AppList: View {
    let setting: Setting
    /// What the row says in place of the catalog's detail, if anything.
    var detail: String?
    /// The chosen apps, as names by identifier.
    @Binding var chosen: [String: String]
    /// Lists the apps to choose from before the chosen ones, rather than after them.
    var candidatesFirst = false
    /// The line under each app to choose from.
    var candidateDetail: String?
    /// Shown in place of the apps while there are none.
    var emptyText: String?
    /// The app bundle to add for one chosen on disk, given the chosen one's path. It's the chosen one, unless the
    /// list identifies an app by another around it, as the microphone list does.
    var addedBundle: (String) -> String = { $0 }
    /// Reads the apps to choose from. It isn't called while the list is greyed out.
    let readCandidates: @MainActor () -> [NamedApp]
    @Environment(\.isEnabled) private var isEnabled
    @ViewState private var apps = AppChoices(candidates: [], chosen: [])
    /// The host saves the choice without notifying SwiftUI. Keep the switches observable so VoiceOver gets the
    /// new value straight away, while the list above keeps its order.
    @ViewState private var selected = Set<String>()

    var body: some View {
        LabeledContent {
            // VoiceOver can read a button's label without its row's, so the label names the list. Voice Control can
            // also use what the button shows, which the label doesn't start with in every language.
            let addTitle = String(bradipo: "Add App…")
            let addToList = String(bradipo: "Add App to \(setting.title())")
            Button(addTitle, action: add)
                .accessibilityLabel(addToList)
                .accessibilityInputLabels([Text(verbatim: addTitle), Text(verbatim: addToList)])
                .takesSearchFocus()
        } label: {
            RowLabel(setting, detail: detail)
        }
        .onAppear(perform: refresh)
        .onReceive(windowFocus) { _ in refresh() }
        .onChange(of: isEnabled) { refresh() }
        // Keep this snapshot while switches are used, so a second click reaches the same app even if it closed.
        // Reopening the list, returning to the window, or adding an app refreshes the groups.
        ForEach(candidatesFirst ? apps.candidates + apps.chosen : apps.chosen + apps.candidates, id: \.id) { app in
            AppToggle(app: app, detail: apps.candidates.contains(app) ? candidateDetail : nil,
                      isChosen: selection(for: app))
        }
        if let emptyText, isEnabled && apps.candidates.isEmpty && apps.chosen.isEmpty {
            Text(emptyText)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// Reading the apps to choose from can be costly, as reading every audio client is, so they're read when the list
    /// is shown rather than kept current. Someone who opens an app to list it comes back to the window afterwards, so
    /// they're read then too.
    private func refresh() {
        apps = AppChoices(candidates: isEnabled ? readCandidates() : [], saved: chosen)
        selected = Set(chosen.keys)
    }

    private func selection(for app: NamedApp) -> Binding<Bool> {
        Binding { selected.contains(app.id) } set: { isChosen in
            chosen[app.id] = isChosen ? app.name : nil
            selected = Set(chosen.keys)
        }
    }

    /// Chooses apps on disk, which needn't be open or using the microphone, such as a game to set up before playing
    /// it. Each is identified as the list identifies the apps to choose from, so it's the same app once it's open or
    /// recording. Choosing one can still do nothing: an app can record through another app or a shared service, as
    /// Safari does through `com.apple.WebKit.GPU`, which the microphone list names instead, and an app without an
    /// icon in the Dock, such as a menu-bar app, is never in front, so it only holds breaks by being open.
    private func add() {
        let panel = NSOpenPanel()
        panel.message = setting.title()
        panel.prompt = String(bradipo: "Add")
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.directoryURL = URL(filePath: "/Applications", directoryHint: .isDirectory)
        NSApp.activate()
        guard panel.runModal() == .OK else { return }
        let added = panel.urls.compactMap { NamedApp(appBundlePath: addedBundle($0.path)) }
        // An app that's already chosen keeps the name it was saved with, which can be the one it had while open
        // rather than its file's, so adding it again changes nothing.
        chosen.merge(added.map { ($0.id, $0.name) }) { saved, _ in saved }
        refresh()
    }
}

/// A switch that chooses an app, beside the app's icon and name. Choosing the app saves its name under its identifier.
private struct AppToggle: View {
    let app: NamedApp
    let detail: String?
    @Binding var isChosen: Bool

    var body: some View {
        Toggle(isOn: $isChosen) {
            Label {
                RowLabel(title: app.name, detail: detail)
            } icon: {
                Image(nsImage: app.icon).resizable().frame(width: 18, height: 18).dimmedWhenDisabled()
            }
        }
    }
}

private extension AppChoices {
    /// - Parameter saved: The chosen apps as Settings saves them, as names by identifier.
    init(candidates: [NamedApp], saved: [String: String]) {
        self.init(candidates: candidates, chosen: saved.map { NamedApp(id: $0.key, name: $0.value) })
    }
}

private extension NamedApp {
    var icon: NSImage {
        // An app that isn't installed, or a daemon without an app, gets the generic program icon.
        let path = id.hasPrefix("/") ? id : NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)?.path
        return path.map(NSWorkspace.shared.icon(forFile:)) ?? NSWorkspace.shared.icon(for: .unixExecutable)
    }
}

private struct LoginToggle: View {
    let login: LoginItem

    var body: some View {
        // When macOS wants the login item approved, turning the switch on opens System Settings. So does a click on
        // the problem, whose words would otherwise read as a button that does nothing.
        Toggle(isOn: Binding { login.status == .enabled } set: { login.setEnabled($0) }) {
            RowLabel(.launchAtLogin, problem: login.status == .requiresApproval
                ? RowLabel.Problem(String(bradipo: "Approve in System Settings…"),
                                   fix: SMAppService.openSystemSettingsLoginItems)
                : nil)
        }
        .takesSearchFocus()
        .onAppear(perform: login.refresh)
        .onReceive(windowFocus) { _ in login.refresh() }
    }
}

/// What the menu bar shows at one of its moments: the sloth or the countdown. The rows of the three moments share the
/// choice saved, which shows the countdown from one of them on (see `MenuBarCountdown.showing(_:at:)`), so choosing
/// in one row can change what the others show.
private struct MenuBarMoment: View {
    let setting: Setting
    let moment: MenuBarCountdown.Moment
    let apply: () -> Void
    @AppStorage(DefaultsKey.menuBarCountdown) private var saved = MenuBarCountdown.default

    /// The detail under the first of the rows, which says why choosing in one row can change the others. Each row's
    /// control has it as its help, as VoiceOver reads a control with its row's title alone.
    private static var help: String? { Setting.menuBarWhileWorking.detail() }

    var body: some View {
        LabeledContent {
            MenuBarMomentPicker(title: setting.title(), help: Self.help, moment: moment, showsCountdown: Binding {
                saved.isShown(at: moment)
            } set: { shown in
                let choice = saved.showing(shown, at: moment)
                guard choice != saved else { return }
                saved = choice
                // Here rather than on a change of the choice saved, which each of the three rows would see.
                apply()
            })
            .fixedSize()
            .takesSearchFocus()
        } label: {
            RowLabel(setting)
        }
    }
}

/// The control of a moment's row, which is AppKit's so that VoiceOver can read its pictures (see
/// `MenuBarMomentControl`).
private struct MenuBarMomentPicker: NSViewRepresentable {
    let title: String
    let help: String?
    let moment: MenuBarCountdown.Moment
    @Binding var showsCountdown: Bool

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> MenuBarMomentControl {
        let control = MenuBarMomentControl(moment: moment, title: title, help: help)
        control.target = context.coordinator
        control.action = #selector(Coordinator.choose(_:))
        return control
    }

    func updateNSView(_ control: MenuBarMomentControl, context: Context) {
        context.coordinator.parent = self
        control.showsCountdown = showsCountdown
    }

    @MainActor
    final class Coordinator: NSObject {
        var parent: MenuBarMomentPicker

        init(_ parent: MenuBarMomentPicker) {
            self.parent = parent
        }

        @objc func choose(_ control: MenuBarMomentControl) {
            parent.showsCountdown = control.showsCountdown
        }
    }
}

/// Today and the days before it, with what their breaks did, as a table where it fits, or else as a list. The store's
/// days follow a break that ends, the history being cleared, and midnight, while Settings is open.
private struct RecentDays: View {
    let history: BreakHistoryStore

    var body: some View {
        let week = BreakHistoryText.Week(history.recentDays(BreakHistory.dayCount), in: .autoupdatingCurrent)
        if week.rows.isEmpty {
            // A table of zeros, or seven days of No breaks, would only take longer to say the same.
            LabeledContent {
                Text(String(bradipo: "No breaks")).rowTextStyle(.secondary)
            } label: {
                RowLabel(.recentDays)
            }
        } else {
            RowLabel(.recentDays)
                .frame(maxWidth: .infinity, alignment: .leading)
            // The table fits while each row's name takes at most two lines beside the days, which long weekday names
            // or a long translation can prevent.
            ViewThatFits(in: .horizontal) {
                WeekTable(week: week)
                DayList(days: week.days.reversed())
            }
        }
    }
}

/// The week as a table, with a column for each day, oldest first, and a row for each way that some day's breaks ended.
/// Each count keeps its place, so the days can be compared at a glance, and a zero is dim, so the days with breaks
/// stand out.
private struct WeekTable: View {
    let week: BreakHistoryText.Week

    var body: some View {
        Grid(horizontalSpacing: 12, verticalSpacing: 6) {
            GridRow {
                Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                ForEach(week.days.indices, id: \.self) { column in
                    let day = week.days[column]
                    let isToday = column == week.days.count - 1
                    Text(day.shortName)
                        .font(.subheadline)
                        .fontWeight(isToday ? .semibold : nil)
                        .rowTextStyle(isToday ? .primary : .secondary)
                        .fixedSize()
                        // VoiceOver reads each day with its counts, as in the list, from the day's name at the head
                        // of its column. The names of the rows and the numbers are left out, as they'd be read one
                        // by one without what they belong to.
                        .accessibilityLabel(day.accessibilityLabel)
                }
            }
            ForEach(week.rows, id: \.name) { row in
                GridRow {
                    TwoLineWidth(text: row.name)
                        .rowTextStyle(.primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityHidden(true)
                    ForEach(row.counts.indices, id: \.self) { column in
                        // In Western digits without grouping, as bradipo writes numbers everywhere.
                        Text(String(row.counts[column]))
                            .monospacedDigit()
                            .rowTextStyle(row.counts[column] == 0 ? .secondary : .primary)
                            .fixedSize()
                            .accessibilityHidden(true)
                    }
                }
            }
        }
    }
}

/// Text whose ideal width is the narrowest, to within a point, at which it takes no more than two lines, but never
/// narrower than its widest word, so that "Stopped" doesn't take two lines as "Stop" and "ped". Where the lines break
/// is up to the text system, which can wrap Japanese between two characters of a word, as is usual there.
/// `ViewThatFits` measures a view at its ideal size, at which text takes one line, so the table would only fit where
/// the names of its rows fit on one line beside the days. Given a width, the text takes it as it would by itself.
struct TwoLineWidth: View {
    let text: String

    var body: some View {
        Narrowest {
            // Wraps rather than ends in an ellipsis where the row is only one line tall.
            Text(text).fixedSize(horizontal: false, vertical: true)
            Text(words).hidden()
        }
    }

    /// The text's words, each on a line of its own, so that together they're as wide as the widest of them. A word
    /// keeps the punctuation after it, as in "Sluttede,", since a line can't start with that. A language that doesn't
    /// put spaces between its words, such as Thai or Japanese, has them found by its dictionary.
    fileprivate var words: String {
        var words: [Substring] = []
        text.enumerateSubstrings(in: text.startIndex..<text.endIndex,
                                 options: [.byWords, .substringNotRequired]) { _, word, enclosing, _ in
            words.append(text[word.lowerBound..<enclosing.upperBound].prefix { !$0.isWhitespace })
        }
        return words.joined(separator: "\n")
    }

    /// The same width for the banner's phrase.
    @MainActor static func narrowest(for text: BannerText) -> CGFloat {
        let words = BannerText(TwoLineWidth(text: text.string).words, font: text.font)
        return narrowest(line: text.size(), widestWord: words.size().width) { text.size(within: $0).height }
    }

    /// The narrowest width at which a text takes no more than two lines. `line` is its size on one, and `height` gives
    /// its height at a width.
    private nonisolated static func narrowest(line: CGSize, widestWord: CGFloat,
                                              height: (CGFloat) -> CGFloat) -> CGFloat {
        var tooNarrow = widestWord.rounded(.up) - 1
        var wide = line.width.rounded(.up)
        while wide - tooNarrow > 1 {
            let width = ((tooNarrow + wide) / 2).rounded()
            // A third line makes the text at least half as tall again as two lines.
            if height(width) > line.height * 2.5 { tooNarrow = width } else { wide = width }
        }
        return wide
    }

    /// Lays out the text, its first subview, at the narrowest width at which it takes no more than two lines, but no
    /// narrower than its widest word, which its second subview is as wide as. The text's height alone would allow a
    /// width that only fits a word broken in two.
    private struct Narrowest: Layout {
        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
            guard let text = subviews.first, let words = subviews.last else { return .zero }
            guard proposal.width == nil else { return text.sizeThatFits(proposal) }
            let width = narrowest(line: text.sizeThatFits(.unspecified),
                                  widestWord: words.sizeThatFits(.unspecified).width) { width in
                text.sizeThatFits(ProposedViewSize(width: width, height: nil)).height
            }
            return text.sizeThatFits(ProposedViewSize(width: width, height: nil))
        }

        func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
            for subview in subviews {
                subview.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
            }
        }
    }
}

/// The days as a list where the week's table doesn't fit, each on a line of its own with what its breaks did.
private struct DayList: View {
    let days: [BreakHistoryText]

    var body: some View {
        VStack(spacing: 10) {
            ForEach(days.indices, id: \.self) { index in
                let day = days[index]
                if index > 0 { Divider() }
                LabeledContent {
                    // Each on a line of its own, which a long translation can wrap, at the trailing edge like the
                    // values of the other rows.
                    VStack(alignment: .trailing, spacing: 2) {
                        ForEach(day.counts, id: \.self) { Text($0) }
                    }
                    .multilineTextAlignment(.trailing)
                    .rowTextStyle(.secondary)
                } label: {
                    Text(day.name).rowTextStyle(.primary)
                }
                // VoiceOver reads the day and its counts as one, rather than as a name and lines without one. The
                // element that stands for them would have no role, so it's text, as they are.
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(day.accessibilityLabel)
                .accessibilityAddTraits(.isStaticText)
            }
        }
    }
}

/// Clears the history, after asking, as Restore Defaults does for the settings. It's on while anything is saved, as
/// `BreakHistoryStore.hasSavedData` explains.
private struct ClearHistory: View {
    let history: BreakHistoryStore
    @ViewState private var confirming = false

    var body: some View {
        LabeledContent {
            Button(String(bradipo: "Clear History")) { confirming = true }
                .takesSearchFocus()
                .disabled(!history.hasSavedData)
                .alert(String(bradipo: "Clear all history?"), isPresented: $confirming) {
                    Button(String(bradipo: "Cancel"), role: .cancel) {}
                    Button(String(bradipo: "Clear History"), role: .destructive, action: history.clear)
                } message: {
                    Text(String(bradipo: "Every break in it will be deleted from this Mac."))
                }
        } label: {
            RowLabel(.clearHistory)
        }
    }
}

private struct RestoreDefaults: View {
    let host: SettingsHost
    @ViewState private var confirming = false
    @ViewState private var changedKeys: Set<String> = []

    var body: some View {
        LabeledContent {
            Button(String(bradipo: "Restore Defaults")) { confirming = true }
                .takesSearchFocus()
                .disabled(changedKeys.isEmpty && !host.login.isRegistered)
                .alert(String(bradipo: "Restore all settings to their defaults?"), isPresented: $confirming) {
                    Button(String(bradipo: "Cancel"), role: .cancel) {}
                    Button(String(bradipo: "Restore Defaults"), role: .destructive, action: host.restoreDefaults)
                } message: {
                    Text(DefaultsKey.restoreDefaultsMessage(changedKeys: changedKeys,
                                                            launchesAtLogin: host.login.isRegistered))
                }
        } label: {
            RowLabel(.restoreDefaults)
        }
        .onAppear(perform: refresh)
        .onReceive(NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)) { _ in refresh() }
        .onReceive(windowFocus) { _ in refresh() }
    }

    private func refresh() {
        changedKeys = DefaultsKey.customSettings()
    }
}
