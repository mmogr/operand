import XCTest

/// Taking lines away by touch, and undoing it.
@MainActor final class ClearingTouchTests: TouchTestCase {
    /// The hold is far longer than one needs to be, and the line it empties
    /// is still there after it.
    func testAPressHeldOnBackspaceEmptiesTheLineOnceAndQuickPressesDoNot() {
        let screen = Screen(worksheet: worksheet, opening: ["7", "123-x"])
        for _ in 0..<3 { screen.key("backspace").tap() }
        screen.expect(screen.line("12"), "three presses take three characters")
        screen.key("backspace").press(forDuration: 2.5)
        XCTAssertTrue(screen.line("12").waitForNonExistence(timeout: Screen.patience), "The hold left the line")
        screen.press("8")
        screen.expect(screen.line("8"), "the line emptied is there to be typed in")
        screen.expect(screen.line("7"), "the line above is as it was")
        screen.press("Undo", "Undo")
        screen.expect(screen.line("12"), "one undo gives back what the hold took")
    }

    func testALineIsDeletedAndTheWorksheetClearedAndEachIsUndone() {
        let screen = Screen(worksheet: worksheet, opening: ["7", "8-x", "9-x"])
        screen.selectLine()
        screen.press("Delete")
        XCTAssertTrue(screen.line("9 minus x").waitForNonExistence(timeout: Screen.patience), "Delete left the line")
        screen.press("Undo")
        screen.expect(screen.line("9 minus x"), "Undo gives the line back")
        screen.press("Worksheet menu", "Clear worksheet")
        screen.expect(screen.text("This removes 3 lines."), "it is asked first, with how many lines go")
        screen.press("Cancel")
        screen.expect(screen.line("7"), "Cancel leaves the lines")
        screen.press("Worksheet menu", "Clear worksheet", "Clear")
        XCTAssertTrue(screen.line("7").waitForNonExistence(timeout: Screen.patience), "Clear left the lines")
        screen.press("Undo")
        for line in ["7", "8 minus x", "9 minus x"] { screen.expect(screen.line(line), "Undo gives back \(line)") }
        screen.press("Worksheet menu", "Help")
        screen.expect(screen.text("Help"), "Help is in the menu")
    }
}
