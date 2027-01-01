import XCTest

/// The Licences screen of the app as it is built: it lists what the app carries,
/// from the app's own files, and a licence opens. That each file of the list is there
/// and whole is held by the build (scripts/check_engine_bundle.sh), and that each
/// is shown whole by `LicencesScreenTests`.
@MainActor final class LicencesTouchTests: TouchTestCase {
    /// The row whose name and version begin with `start`, scrolled to.
    private func row(_ start: String, in screen: Screen) -> XCUIElement {
        let row = screen.app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", start)).firstMatch
        for _ in 0..<12 where !(row.exists && row.isHittable) { screen.app.swipeUp(velocity: .slow) }
        return row
    }

    /// The app's own, one with a table, and the one that is not in Acknowledgements,
    /// each with words from near its start.
    private static let licences = [
        ("Operand", "GNU AFFERO GENERAL PUBLIC LICENSE"), ("CPython, ", "A. HISTORY OF THE SOFTWARE"),
        ("STIX Two Math", "Copyright 2001-2021 The STIX"),
    ]

    private func open(textIsLargest: Bool) -> Screen {
        let screen = Screen(worksheet: worksheet, opening: ["7"], textIsLargest: textIsLargest, opensMenus: true)
        screen.press(Screen.menu, "Licences")
        screen.expect(screen.app.navigationBars["Licences"], "Licences is in the menu")
        return screen
    }

    func testALicenceOpensFromTheListAndTheListComesBack() {
        let screen = open(textIsLargest: false)
        screen.expect(screen.app.links["https://github.com/mmogr/operand"].firstMatch, "it says where the source is")
        for (name, words) in Self.licences {
            row(name, in: screen).tap()
            screen.expect(screen.text(beginning: words), "the licence of \(name) opens")
            screen.press("BackButton")
            screen.expect(screen.app.navigationBars["Licences"], "back from the licence of \(name)")
        }
    }

    func testALicenceIsReadToItsEndAtTheLargestTextSize() {
        let screen = open(textIsLargest: true)
        row("mpmath", in: screen).tap()
        screen.expect(screen.text(beginning: "Copyright (c) 2005-"), "a licence opens")
        let end = screen.text(beginning: "THIS SOFTWARE IS PROVIDED")
        for _ in 0..<12 where !end.exists { screen.app.swipeUp() }
        screen.expect(end, "a licence scrolls to its end")
        XCTAssertLessThanOrEqual(end.frame.maxX, screen.app.frame.maxX, "The text is wider than the screen")
    }
}
