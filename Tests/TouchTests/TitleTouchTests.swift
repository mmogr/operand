import XCTest

/// What a touch does while a section's title is typed.
@MainActor final class TitleTouchTests: TouchTestCase {
    /// Above the system's keyboard a closed phone has no room for all of the
    /// bar's items, so Graph is in its menu while a title is typed. On its side
    /// the bar has the menu alone, title or not, so the rest is in that too.
    /// The menu goes as something is chosen from it, and by no tap beside it,
    /// which did not always put it away on a slow machine. Graph chosen from it
    /// ends the title, which keeps what was typed, and the system's keyboard goes,
    /// so the keypad has its place to itself once the graph is put away.
    func testTheBarsMenuOpensWhileATitleIsTyped() {
        let screen = Screen(worksheet: worksheet, opening: ["1"], ["2"])
        let keyboard = screen.app.keyboards.firstMatch
        let graphHasRoom = screen.graphButton.waitForExistence(timeout: 5)
        func typeATitle() {
            screen.app.textFields["Section title"].firstMatch.place(across: 0.1).tap()
            screen.expect(keyboard, "a tap on a title brings up the system's keyboard")
            XCTAssertTrue(screen.graphButton.waitForNonExistence(timeout: Screen.patience), "Graph is in the bar still")
        }
        func openTheMenu(_ turn: Int) {
            let undoIsInTheBar = screen.key("Undo").exists
            screen.press(Screen.menu)
            if !undoIsInTheBar { screen.expect(screen.key("Undo"), "the bar's menu has Undo, turn \(turn)") }
            screen.expect(screen.key("Help"), "the bar's menu has Help, turn \(turn)")
            screen.expect(screen.key("Graph"), "and Graph, turn \(turn)")
            XCTAssertTrue(keyboard.exists, "The menu ended the title")
        }
        typeATitle()
        for turn in 1...2 {
            openTheMenu(turn)
            screen.press("Clear worksheet")
            screen.expect(screen.text("This removes 2 lines."), "Clear worksheet asks first, turn \(turn)")
            screen.press("Cancel")
            screen.expect(keyboard, "the title is typed still after Cancel, turn \(turn)")
        }
        screen.line("2").tap()
        if graphHasRoom { screen.expect(screen.graphButton, "Graph is in the bar once the title is typed") }
        typeATitle()
        screen.app.typeText("Rents")
        openTheMenu(3)
        screen.press("Graph")
        screen.expect(screen.graph, "Graph in the menu shows the graph")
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
}
