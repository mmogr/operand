import XCTest

/// Help, Licences and Variables each have a button that closes them, on every page,
/// and a drag down closes them as well.
@MainActor final class ClosingTouchTests: TouchTestCase {
    /// Taps the close button of the page called `title`, and waits for the sheet to go.
    private func close(_ title: String, in screen: Screen, line: UInt = #line) {
        let page = screen.app.navigationBars[title]
        screen.expect(page, "\(title) opens", line: line)
        // The bar is at the side of a closed iPhone Duo, and the button not in the title's.
        let button = screen.key("Close")
        screen.expect(button, "\(title) has a button that is read as Close", line: line)
        button.tap()
        XCTAssertTrue(
            page.waitForNonExistence(timeout: Screen.patience), "Close left \(title) open", line: line)
        screen.expect(screen.key("7"), "the keypad is there again", line: line)
    }

    func testEachPageOfASheetHasAButtonThatClosesIt() {
        let screen = Screen(worksheet: worksheet, opening: ["x:4"], opensMenus: true)
        screen.press(Screen.menu, "Help")
        close("Help", in: screen)
        screen.press(Screen.menu, "Licences")
        close("Licences", in: screen)
        screen.press(Screen.menu, "Licences")
        screen.app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Operand'")).firstMatch.tap()
        // The licence's, which closes the sheet and does not go back to the list.
        close("Operand", in: screen)
        XCTAssertFalse(screen.app.navigationBars["Licences"].exists, "Close went back to the list")
        screen.press("Variables")
        close("Variables", in: screen)
    }

    func testADragDownClosesHelp() {
        let screen = Screen(worksheet: worksheet, opening: ["7"], opensMenus: true)
        screen.press(Screen.menu, "Help")
        let help = screen.app.navigationBars["Help"]
        screen.expect(help, "Help opens")
        let bar = help.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        bar.drag(to: bar.withOffset(CGVector(dx: 0, dy: screen.app.frame.height * 0.7)), speed: 1500)
        XCTAssertTrue(help.waitForNonExistence(timeout: Screen.patience), "A drag down left Help open")
    }

    /// A tool's example, which a long press on the tool shows, is two lines: its sheet
    /// is as tall as those, and not half the screen.
    func testAnExamplesSheetIsAsTallAsTheExample() {
        let screen = Screen(worksheet: worksheet, opening: ["12-x"])
        screen.expectAnswers(1)
        screen.press(Screen.tools)
        screen.key("badge Plot").press(forDuration: 1)
        let sheet = screen.app.scrollViews.containing(.staticText, identifier: "Plot").firstMatch
        screen.expect(sheet, "a long press on a tool shows its example")
        let whole = screen.app.frame.height
        XCTAssertGreaterThan(sheet.frame.minY, whole * 0.5, "The sheet is taller than its example")
    }
}
