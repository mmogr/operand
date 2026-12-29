import XCTest

/// What a touch does while a section's title is typed.
@MainActor final class TitleTouchTests: TouchTestCase {
    /// Above the system's keyboard a closed phone has no room for all of the
    /// bar's items, so Graph is in its menu while a title is typed. On its side
    /// the bar has the menu alone, title or not, so the rest is in that too.
    /// A phone that does not fold has the bar across the top, where that
    /// keyboard takes no room from it, so Graph stays in the bar, the menu has
    /// no Graph, and Graph is chosen in the bar. The test goes by where the bar
    /// is (`graphStays`) and holds the one or the other.
    /// The menu goes as something is chosen from it, and by no tap beside it,
    /// which did not always put it away on a slow machine. Graph chosen while a
    /// title is typed ends the title, which keeps what was typed, and the
    /// system's keyboard goes, so the keypad has its place to itself once the
    /// graph is put away.
    func testTheBarsMenuOpensWhileATitleIsTyped() {
        let screen = Screen(worksheet: worksheet, opening: ["1"], ["2"])
        let keyboard = screen.app.keyboards.firstMatch
        let graphHasRoom = screen.graphButton.waitForExistence(timeout: 5)
        // A bar down one side has Graph over its menu, and one across the top
        // has the two side by side.
        let graphStays = graphHasRoom && screen.graphButton.frame.maxY > screen.key(Screen.menu).frame.minY
        typeATitle(on: screen, graphStays: graphStays)
        for turn in 1...2 {
            openTheMenu(of: screen, turn: turn, graphStays: graphStays)
            screen.press("Clear worksheet")
            screen.expect(screen.text("This removes 2 lines."), "Clear worksheet asks first, turn \(turn)")
            screen.press("Cancel")
            screen.expect(keyboard, "the title is typed still after Cancel, turn \(turn)")
            if graphStays { screen.expect(screen.graphButton, "Graph is in the bar still, turn \(turn)") }
        }
        screen.line("2").tap()
        if graphHasRoom { screen.expect(screen.graphButton, "Graph is in the bar once the title is typed") }
        typeATitle(on: screen, graphStays: graphStays)
        screen.app.typeText("Rents")
        if graphStays {
            screen.graphButton.tap()
        } else {
            openTheMenu(of: screen, turn: 3, graphStays: graphStays)
            screen.press("Graph")
        }
        screen.expect(screen.graph, "Graph in the \(graphStays ? "bar" : "menu") shows the graph")
        XCTAssertTrue(keyboard.waitForNonExistence(timeout: Screen.patience), "Graph left the title half typed")
        let title = screen.app.textFields.matching(NSPredicate(format: "label == 'Section title' AND value == 'Rents'"))
        screen.expect(title.firstMatch, "the title is kept as it was typed")
        if graphHasRoom {
            screen.expect(screen.graphButton, "Graph is in the bar once it has ended the title")
            screen.graphButton.tap()
        } else {
            screen.press(Screen.menu, "Graph")
        }
        screen.expect(screen.key("execute"), "the keypad is back once the graph is put away")
        XCTAssertFalse(keyboard.exists, "The system's keyboard came back with the keypad")
    }

    /// Taps the first title, and holds that the system's keyboard comes, and
    /// that Graph is in the bar then where it stays there, and out of it where
    /// it does not.
    private func typeATitle(on screen: Screen, graphStays: Bool) {
        screen.app.textFields["Section title"].firstMatch.place(across: 0.1).tap()
        screen.expect(screen.app.keyboards.firstMatch, "a tap on a title brings up the system's keyboard")
        if graphStays {
            screen.expect(screen.graphButton, "Graph stays in a bar across the top while a title is typed")
        } else {
            XCTAssertTrue(screen.graphButton.waitForNonExistence(timeout: Screen.patience), "Graph is in the bar still")
        }
    }

    /// Opens the bar's menu, and holds that it has Help, Undo where the bar
    /// has none, and Graph just where the bar has none, and that the title is
    /// typed still.
    private func openTheMenu(of screen: Screen, turn: Int, graphStays: Bool) {
        let undoIsInTheBar = screen.key("Undo").exists
        screen.press(Screen.menu)
        if !undoIsInTheBar { screen.expect(screen.key("Undo"), "the bar's menu has Undo, turn \(turn)") }
        screen.expect(screen.key("Help"), "the bar's menu has Help, turn \(turn)")
        if graphStays {
            XCTAssertFalse(screen.key("Graph").exists, "The menu has Graph, and so has the bar, turn \(turn)")
        } else {
            screen.expect(screen.key("Graph"), "and Graph, turn \(turn)")
        }
        XCTAssertTrue(screen.app.keyboards.firstMatch.exists, "The menu ended the title")
    }
}
