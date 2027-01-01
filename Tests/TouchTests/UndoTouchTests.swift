import XCTest

/// Undo with nothing left to undo, and Redo in the bar's menu.
@MainActor final class UndoTouchTests: TouchTestCase {
    func testUndoSaysThereIsNothingToUndoAndRedoIsInBothMenus() {
        let screen = Screen(worksheet: worksheet, opening: ["7"], opensMenus: true)
        XCTAssertFalse(screen.key("Undo").isEnabled, "There is a step to undo in a worksheet just opened")
        screen.press("8")
        screen.expect(screen.line("78"), "a digit is typed")
        XCTAssertTrue(screen.key("Undo").isEnabled, "A digit typed cannot be undone")
        screen.press("Undo")
        screen.expect(screen.line("7"), "Undo takes the digit away")
        let spent = screen.key("Undo, nothing to undo")
        screen.expect(spent, "Undo says that there is nothing to undo")
        spent.tap()
        XCTAssertTrue(screen.line("7").exists, "A tap on Undo with nothing to undo changed the line")
        screen.openUndosMenu("Undo, nothing to undo")
        screen.expect(screen.key("Redo"), "a press held on it shows Redo")
        screen.press("Redo")
        screen.expect(screen.line("78"), "Redo makes the change again")
        screen.press("Undo", Screen.menu)
        screen.expect(screen.key("Redo"), "the bar's menu has Redo")
        XCTAssertTrue(screen.key("Redo").isEnabled, "Redo is dim with a step to redo")
        screen.press("Redo")
        screen.expect(screen.line("78"), "Redo in the bar's menu makes the change again")
        screen.press(Screen.menu)
        screen.expect(screen.key("Redo"), "the bar's menu has Redo with nothing to redo")
        XCTAssertFalse(screen.key("Redo").isEnabled, "Redo is not dim with nothing to redo")
    }
}
