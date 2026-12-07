import AppKit
import SwiftUI
import Testing
@testable import bradipo

/// The size of `view` where nothing limits it, which is how `ViewThatFits` measures the views it chooses between.
@MainActor private func idealSize(of view: some View) -> CGSize {
    _ = NSApplication.shared
    return NSHostingView(rootView: view).fittingSize
}

// The longest of the names in English, and Stopped in Swahili, which two lines would fit narrower than its first word
// by breaking that word in the middle. Each comes with the narrowest of the ways to split it into two lines between
// its words.
@MainActor @Test(arguments: [
    ("Long breaks counted from time away", "Long breaks counted\nfrom time away"),
    ("Vilimalizwa mapema", "Vilimalizwa\nmapema"),
])
func aNameOfSeveralWordsTakesUpToTwoLinesWithoutBreakingOne(name: String, split: String) throws {
    let size = idealSize(of: TwoLineWidth(text: name))
    #expect(size.width < idealSize(of: Text(name)).width)
    #expect(size.height <= idealSize(of: Text("\(name)\n\(name)")).height)
    let widestWord = try #require(name.split(separator: " ").map { idealSize(of: Text($0)).width }.max())
    #expect(size.width >= widestWord)
    // No wider than the split, to within the point of the search, or the table would give way to the list where it
    // would still fit.
    #expect(size.width <= idealSize(of: Text(split)).width + 1)
}

@MainActor @Test(arguments: ["Stopped", "Viliahirishwa"])
func aNameOfOneWordKeepsItsWidth(name: String) {
    // Two lines would only fit it narrower broken in the middle, as "Stop" and "ped".
    #expect(idealSize(of: TwoLineWidth(text: name)) == idealSize(of: Text(name)))
}
