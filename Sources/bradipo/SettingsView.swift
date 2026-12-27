import BradipoCore
import SwiftUI

/// SwiftUI's `@State` is a macro in the macOS 27 SDK, and its plug-in ships only with Xcode.
/// The property wrapper of the same name still builds with the Command Line Tools.
typealias ViewState = State

/// A sidebar of sections next to the selected section's form, like System Settings.
/// Typing in the sidebar's search field lists the sections and settings that match instead.
struct SettingsView: View {
    let host: SettingsHost
    @ViewState private var navigation = SettingsNavigation()
    /// The setting a search result points at, or the day of the working hours, marked in its form for a moment.
    @ViewState private var marked: SettingsSearch.Place?
    @ViewState private var unmark: Task<Void, Never>?
    /// Where the form is scrolled. Scrolling to its first box instead would leave the space above it out of sight.
    @ViewState private var formScroll = ScrollPosition(edge: .top)
    @FocusState private var listHasKeyboard: Bool
    /// The setting, or the day of the working hours, whose control has the keyboard. Choosing a search result puts the
    /// keyboard on its control.
    @FocusState private var focus: SettingsSearch.Place?
    /// The last search result's request for the keyboard, while the form has yet to say where the keyboard went.
    @ViewState private var focusRequest: FocusRequest?
    @Environment(\.calendar) private var calendar

    var body: some View {
        // The sidebar is the only way around, so it can't be collapsed.
        NavigationSplitView(columnVisibility: .constant(.all)) {
            VStack(spacing: 6) {
                // A choice marks its row again, also when it's the result that typing already showed.
                SearchField(text: $navigation.query) { offset in
                    if navigation.move(by: offset) { mark() }
                } submit: {
                    chooseSelection(focusing: true)
                }
                .padding(.horizontal, 10)
                ScrollViewReader { list in
                    // A list's selection is optional, but a section is always showing.
                    List(selection: Binding { navigation.selectedRow } set: { if let place = $0 { navigation.choose(place) } }) {
                        ForEach(navigation.sections, id: \.place, content: result)
                        if !navigation.settings.isEmpty {
                            Section(String(bradipo: "Settings")) {
                                ForEach(navigation.settings, id: \.place, content: result)
                            }
                        }
                    }
                    .overlay {
                        // `ContentUnavailableView.search` has SwiftUI's words, which are English in the languages of
                        // bradipo that macOS lacks, such as Swahili. This is the same view with bradipo's words. A
                        // `String` shows the query as typed, not as Markdown. Invisible direction isolates around it
                        // keep it, and the line around it, in place where it runs the other way from the text, as a
                        // Latin query does in Urdu. Foundation adds them by itself only in some cases, and not for a
                        // Latin query at the start of the string, where Urdu has it. The locale is bradipo's, as
                        // SwiftUI's view had, so that accessibility reads the words in their own language, not the
                        // person's. SwiftUI greys the title as much as the description. It's in the primary color
                        // instead, as in System Settings.
                        if navigation.places.isEmpty {
                            ContentUnavailableView {
                                Label(String(bradipo: "No Results for “\("\u{2068}\(navigation.query)\u{2069}")”"),
                                      systemImage: "magnifyingglass")
                                .foregroundStyle(.primary)
                            } description: {
                                Text(String(bradipo: "Check the spelling or try a new search."))
                            }
                            .environment(\.locale, .interface)
                        }
                    }
                    // The arrow keys move the selection from the search field, which doesn't scroll the list. It
                    // follows the row selected, which after a link to a setting is the setting's section, so a search
                    // that lists that setting afterwards moves the row while the selection stays the same.
                    .onChange(of: navigation.selectedRow) {
                        if let row = navigation.selectedRow { list.scrollTo(row) }
                    }
                    // Tab into the list chooses the result that typing selected, and leaves the keyboard there.
                    .focused($listHasKeyboard)
                    // Return in the list uses the selected result, as it does in the search field.
                    .onKeyPress(.return) {
                        chooseSelection(focusing: true)
                        return .handled
                    }
                    .onChange(of: listHasKeyboard) {
                        if listHasKeyboard { chooseSelection(focusing: false) }
                    }
                }
            }
            .toolbar(removing: .sidebarToggle)
            // The width only takes effect as the column's outermost modifier.
            .navigationSplitViewColumnWidth(215)
        } detail: {
            let section = navigation.selection.section
            ScrollViewReader { form in
                Form {
                    // It comes first, as it shows what the settings below it do. It isn't a setting, so the catalog
                    // doesn't have it.
                    if section == .rhythm { Section { BreakCycleStrip() } }
                    ForEach(section.groups, id: \.self) { group in
                        Section {
                            ForEach(group, id: \.self) { setting in
                                let whole = SettingsSearch.Place(section: section, setting: setting)
                                // The working hours, the lists of apps and the history's days take more than one row
                                // of the form.
                                Group(subviews: SettingRow(setting: setting, host: host)
                                    .environment(\.searchFocus, SearchFocus(place: whole, focus: $focus))) { rows in
                                    ForEach(rows) { row in
                                        // A row of the working hours can be a day's, which a search for its name
                                        // points at.
                                        let place = SettingsSearch.Place(section: section, setting: setting,
                                                                         weekday: row.containerValues.weekday)
                                        // A search for a day marks only its row, and one for the setting all of them.
                                        let isMarked = marked == place || marked == whole
                                        Group {
                                            if place.weekday != nil { row.id(place) } else { row }
                                        }
                                        .background {
                                            // A grouped form ignores a row background, so reach past the row's padding.
                                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                                .fill(Color.accentColor.opacity(isMarked ? 0.2 : 0))
                                                .padding(.horizontal, -8)
                                                .padding(.vertical, -5)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                .formStyle(.grouped)
                .environment(\.showSetting, show)
                .scrollPosition($formScroll)
                // A long section can have the row scrolled out of sight. A grouped form scrolls to its boxes,
                // which the groups identify. A day of the working hours identifies its row itself, as a long week can
                // have it far below the top of its box, where no control may take the keyboard to scroll it into
                // sight, as on a day off.
                .onChange(of: marked) {
                    guard let marked, let setting = marked.setting else { return }
                    if marked.weekday != nil {
                        form.scrollTo(marked, anchor: .center)
                    } else if let box = section.groups.first(where: { $0.contains(setting) }) {
                        form.scrollTo(box, anchor: .top)
                    }
                }
                // The sections share one form, which would open another as far down as the last was scrolled.
                // It opens at its top instead, unless a search result marks one of its settings to scroll to.
                .onChange(of: section) {
                    if navigation.selection.setting == nil { formScroll.scrollTo(edge: .top) }
                }
            }
            .navigationTitle(section.title())
        }
        .frame(minWidth: 720, minHeight: 480)
        // Esc ends a search from anywhere in the window, except while a row's length is being typed, which it
        // cancels first. The search field does it for itself.
        .onExitCommand { navigation.query = "" }
        .onChange(of: navigation.selection) { mark() }
        .onChange(of: focus) { checkFocus() }
        // The controls show and take times and numbers as the person writes them, such as 21:00 or "1.000" for one
        // thousand, while the text is in bradipo's language. See `Locale.own`.
        .environment(\.locale, .own)
    }

    /// A result in the sidebar. A click on it chooses it and puts the keyboard on its setting, as Return does. The
    /// list's selection says only that the click chose another result, not one that was selected already. The list
    /// keeps a few points around the result's own view, where a click only selects it, as the arrow keys do.
    private func result(_ hit: SettingsSearch.Hit) -> some View {
        SidebarLabel(hit: hit)
            // Across the row, and not only on its words.
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .contentShape(.rect)
            .simultaneousGesture(TapGesture().onEnded {
                navigation.choose(hit.place)
                mark()
                focusSelection()
            })
    }

    /// Shows a setting that a row links to, such as the switch in another section that a greyed-out row waits for, as a
    /// click on a search result does.
    private func show(_ place: SettingsSearch.Place) {
        navigation.show(place)
        mark()
        focusSelection()
    }

    /// Chooses the selected result. Return also puts the keyboard on it, while someone who's still looking through the
    /// results keeps it where it is.
    private func chooseSelection(focusing: Bool) {
        guard navigation.chooseSelection() else { return }
        mark()
        if focusing { focusSelection() }
    }

    /// Puts the keyboard on the control of the chosen setting, or day. The working hours' first row is only their
    /// title, so for them it's the first day with hours, in the order of the rows. The form shows the setting's
    /// section only after this update, so it waits for that. Where the control can't take the keyboard, it stays
    /// where it is (see `SearchFocusTarget`).
    private func focusSelection() {
        var place = navigation.selection
        guard place.setting != nil else { return }
        if place.setting == .workingHours, place.weekday == nil {
            let week = WorkingHours(rawValue: UserDefaults.standard.string(forKey: DefaultsKey.workingHours) ?? "")
            guard let day = calendar.firstDayWithHours(in: week) else { return }
            place = .init(section: place.section, setting: place.setting, weekday: day)
        }
        let request = FocusRequest(place: place)
        focusRequest = request
        DispatchQueue.main.async {
            focus = request.place
            // The form puts the keyboard on the control as it updates, and says so only some updates later.
            DispatchQueue.main.async {
                if request.window?.firstResponder === request.responder {
                    // The keyboard stayed, and nothing's left to watch.
                    if focusRequest === request { focusRequest = nil }
                } else {
                    request.landed = request.window?.firstResponder
                }
            }
        }
    }

    /// Gives the keyboard back to the search field or the list it came from if the form says that a search result put
    /// it on another setting's control, as SwiftUI does where the control asked for can't take it, such as a pop-up
    /// that still answers for its place after keyboard navigation was turned off (see `SearchFocusTarget`). Someone
    /// who has moved the keyboard on since keeps it where they put it.
    private func checkFocus() {
        guard let request = focusRequest, let focus else { return }
        focusRequest = nil
        if focus != request.place, request.landed == nil || request.window?.firstResponder === request.landed {
            request.giveBack()
        }
    }

    /// A search result's request for the keyboard.
    @MainActor
    private final class FocusRequest {
        let place: SettingsSearch.Place
        let window = NSApp.keyWindow
        /// Where the keyboard was, in the search field or the list.
        let responder = NSApp.keyWindow?.firstResponder
        /// Where the form put the keyboard.
        var landed: NSResponder?
        /// The search field's typing goes through a text view that the window lends it, which the field gets back
        /// with the insertion point where it was.
        private let field: NSTextField?
        private let selected: NSRange?

        init(place: SettingsSearch.Place) {
            self.place = place
            let editor = responder as? NSTextView
            field = editor?.isFieldEditor == true ? editor?.delegate as? NSTextField : nil
            selected = editor?.selectedRange()
        }

        func giveBack() {
            if let field, let selected {
                window?.makeFirstResponder(field)
                field.currentEditor()?.selectedRange = selected
            } else {
                window?.makeFirstResponder(responder)
            }
        }
    }

    private func mark() {
        unmark?.cancel()
        marked = navigation.selection.setting == nil ? nil : navigation.selection
        guard marked != nil else { return }
        unmark = Task {
            try? await Task.sleep(for: .seconds(1.5))
            if !Task.isCancelled { withAnimation { marked = nil } }
        }
    }
}

/// A section's symbol on a colored tile beside the title of the section or of one of its settings,
/// with the letters a search matched picked out.
private struct SidebarLabel: View {
    let hit: SettingsSearch.Hit

    var body: some View {
        Label {
            // Two settings can differ only in their last words.
            Text(title).lineLimit(2)
        } icon: {
            // A sidebar draws its icons' symbols at a large image scale, at which the widest, such as the chart, come
            // close to the tile's edges. The medium scale keeps them clear and, unlike fitting each into a square,
            // keeps their sizes relative to each other.
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .semibold))
                .imageScale(.medium)
                .foregroundStyle(.white)
                .frame(width: 20, height: 20)
                .background(tint.gradient, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
        }
        // Only the tile's symbol shows which section a setting is in.
        .accessibilityLabel(place.setting == nil ? place.title() : "\(place.title()), \(place.section.title())")
    }

    private var place: SettingsSearch.Place { hit.place }

    private var title: AttributedString {
        var title = AttributedString(place.title())
        for match in hit.matches {
            if let range = Range(match, in: title) { title[range].backgroundColor = .accentColor.opacity(0.35) }
        }
        return title
    }

    private var symbol: String {
        switch place.section {
        case .rhythm: "timer"
        case .workingHours: "briefcase.fill"
        case .breakScreen: "inset.filled.bottomthird.rectangle"
        case .sounds: "speaker.wave.2.fill"
        case .automation: "bolt.fill"
        case .meetings: "video.fill"
        case .apps: "square.grid.2x2.fill"
        case .history: "chart.bar.fill"
        case .general: "gearshape.fill"
        }
    }

    private var tint: Color {
        switch place.section {
        case .rhythm: .green
        case .workingHours: .orange
        case .breakScreen: .purple
        case .sounds: .pink
        case .automation: .indigo
        case .meetings: .teal
        case .apps: .blue
        case .history: .brown
        case .general: .gray
        }
    }
}

/// AppKit's search field, whose delegate hears the arrow keys and Return while the field keeps the keyboard,
/// so they can move through the sidebar as someone types.
private struct SearchField: NSViewRepresentable {
    @Binding var text: String
    /// Moves the sidebar's selection down by this many rows, or up if negative.
    let move: (Int) -> Void
    let submit: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> NSSearchField {
        let field = NSSearchField()
        let title = String(bradipo: "Search")
        field.placeholderString = title
        field.toolTip = "\(title) (⌘F)"
        field.delegate = context.coordinator
        // While the field doesn't have the keyboard, its clear button empties it with only this action to say so.
        field.target = context.coordinator
        field.action = #selector(Coordinator.textChanged(_:))
        return field
    }

    func updateNSView(_ field: NSSearchField, context: Context) {
        context.coordinator.parent = self
        if field.stringValue != text { field.stringValue = text }
    }

    @MainActor
    final class Coordinator: NSObject, NSSearchFieldDelegate {
        var parent: SearchField

        init(_ parent: SearchField) {
            self.parent = parent
        }

        func controlTextDidChange(_ notification: Notification) {
            if let field = notification.object as? NSSearchField { textChanged(field) }
        }

        @objc func textChanged(_ field: NSSearchField) {
            if parent.text != field.stringValue { parent.text = field.stringValue }
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            switch selector {
            case #selector(NSResponder.moveDown(_:)): parent.move(1)
            case #selector(NSResponder.moveUp(_:)): parent.move(-1)
            case #selector(NSResponder.insertNewline(_:)): parent.submit()
            default: return false
            }
            return true
        }
    }
}
