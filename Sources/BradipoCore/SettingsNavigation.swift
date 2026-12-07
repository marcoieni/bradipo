import Foundation

/// Where the settings window is, and where its search takes it.
///
/// Typing only previews: the best match shows at once, and emptying the query goes back to the section chosen
/// before the search. A click, an arrow key or Return chooses a place, so its section stays afterwards.
public struct SettingsNavigation: Sendable {
    /// The place the window shows. While a search finds nothing, it's the last place shown.
    public private(set) var selection = SettingsSearch.Place(section: .rhythm)
    /// The section last chosen, which a search that's given up goes back to.
    private var home = SettingsSection.rhythm
    /// What the query finds. Nil while there's no search.
    private var results: SettingsSearch.Results?
    private var search: SettingsSearch?
    public var query = "" {
        didSet {
            // The search field reports its text again a moment after typing stops, which mustn't undo a choice.
            guard query != oldValue else { return }
            if query.allSatisfy(\.isWhitespace) {
                results = nil
            } else {
                let locale = Locale.interface
                if search?.locale != locale { search = SettingsSearch(in: locale) }
                results = search?.results(for: query)
            }
            selection = results == nil ? .init(section: home) : results?.preview ?? selection
        }
    }

    public init() {}

    /// The sections the sidebar lists: all of them, or during a search the ones whose own titles match.
    public var sections: [SettingsSearch.Hit] {
        results?.sections ?? SettingsSection.allCases.map { .init(place: .init(section: $0)) }
    }

    /// The settings a search found, which the sidebar lists under the sections.
    public var settings: [SettingsSearch.Hit] {
        results?.settings ?? []
    }

    /// Every place the sidebar lists, from top to bottom.
    public var places: [SettingsSearch.Place] {
        (sections + settings).map(\.place)
    }

    /// The row the sidebar selects: the place shown, or else its section, as after a link to a setting, which the
    /// sidebar lists only during a search. Nil while the sidebar lists neither, as while a search finds nothing.
    public var selectedRow: SettingsSearch.Place? {
        let places = places
        return places.contains(selection) ? selection : places.first { $0 == .init(section: selection.section) }
    }

    /// For a click on a row of the sidebar.
    public mutating func choose(_ place: SettingsSearch.Place) {
        selection = place
        home = place.section
    }

    /// For a row's link to a setting elsewhere, such as the switch in another section that a greyed-out row waits for:
    /// ends the search, whose results needn't list the setting, and chooses the setting's place. The sidebar then
    /// selects the setting's section.
    public mutating func show(_ place: SettingsSearch.Place) {
        query = ""
        choose(place)
    }

    /// For the arrow keys: chooses the place this many rows down the sidebar from the selected row, or up if negative,
    /// stopping at the first and the last, and says so. It can't while a search that found nothing
    /// leaves no row selected.
    @discardableResult
    public mutating func move(by offset: Int) -> Bool {
        let places = places
        guard let row = selectedRow, let index = places.firstIndex(of: row) else { return false }
        choose(places[min(max(index + offset, 0), places.count - 1)])
        return true
    }

    /// For Return, and for a click on the row that typing already selected: chooses the selection and says so,
    /// unless the sidebar doesn't list it, as after a search that found nothing, or after a link to a setting, which
    /// leaves the setting's section selected. Choosing that section instead would end the setting's mark in the form
    /// early.
    @discardableResult
    public mutating func chooseSelection() -> Bool {
        guard places.contains(selection) else { return false }
        choose(selection)
        return true
    }
}
