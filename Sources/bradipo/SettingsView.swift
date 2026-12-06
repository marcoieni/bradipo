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
    /// The setting a search result points at, marked in its form for a moment.
    @ViewState private var marked: Setting?
    @ViewState private var unmark: Task<Void, Never>?
    /// Where the form is scrolled. Scrolling to its first box instead would leave the space above it out of sight.
    @ViewState private var formScroll = ScrollPosition(edge: .top)
    @FocusState private var listHasKeyboard: Bool

    var body: some View {
        // The sidebar is the only way around, so it can't be collapsed.
        NavigationSplitView(columnVisibility: .constant(.all)) {
            VStack(spacing: 6) {
                // A choice marks its row again, also when it's the result that typing already showed.
                SearchField(text: $navigation.query) { offset in
                    if navigation.move(by: offset) { mark() }
                } submit: {
                    chooseSelection()
                }
                .padding(.horizontal, 10)
                ScrollViewReader { list in
                    // A list's selection is optional, but a section is always showing.
                    List(selection: Binding { navigation.selection } set: { if let place = $0 { navigation.choose(place) } }) {
                        ForEach(navigation.sections, id: \.place, content: SidebarLabel.init)
                        if !navigation.settings.isEmpty {
                            Section(String(bradipo: "Settings")) {
                                ForEach(navigation.settings, id: \.place, content: SidebarLabel.init)
                            }
                        }
                    }
                    .overlay {
                        // SwiftUI's own words for no results are in the language of the view's locale, which is the
                        // person's own here, so they get bradipo's language, as the rest of the window.
                        if navigation.places.isEmpty {
                            ContentUnavailableView.search(text: navigation.query).environment(\.locale, .interface)
                        }
                    }
                    // The arrow keys move the selection from the search field, which doesn't scroll the list.
                    .onChange(of: navigation.selection) { list.scrollTo(navigation.selection) }
                    // The list only reports a click that changes its selection. A click on the result that
                    // typing already selected still moves the keyboard into the list, so that chooses it.
                    .focused($listHasKeyboard)
                    .onChange(of: listHasKeyboard) {
                        if listHasKeyboard { chooseSelection() }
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
                    ForEach(section.groups, id: \.self) { group in
                        Section {
                            ForEach(group, id: \.self) { setting in
                                SettingRow(setting: setting, host: host)
                                    .background {
                                        // A grouped form ignores a row background, so reach past the row's padding.
                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .fill(Color.accentColor.opacity(setting == marked ? 0.2 : 0))
                                            .padding(.horizontal, -8)
                                            .padding(.vertical, -5)
                                    }
                            }
                        }
                    }
                }
                .formStyle(.grouped)
                .scrollPosition($formScroll)
                // A long section can have the row scrolled out of sight. A grouped form scrolls to its boxes,
                // which the groups identify, but not to the rows inside them.
                .onChange(of: marked) {
                    if let marked, let box = section.groups.first(where: { $0.contains(marked) }) {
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
        // The controls show and take times and numbers as the person writes them, such as 21:00 or "1.000" for one
        // thousand, while the text is in bradipo's language. See `Locale.own`.
        .environment(\.locale, .own)
    }

    private func chooseSelection() {
        if navigation.chooseSelection() { mark() }
    }

    private func mark() {
        unmark?.cancel()
        marked = navigation.selection.setting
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
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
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
        case .breakScreen: "sparkles"
        case .sounds: "speaker.wave.2.fill"
        case .automation: "bolt.fill"
        case .meetings: "video.fill"
        case .apps: "macwindow"
        case .history: "clock.arrow.circlepath"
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
