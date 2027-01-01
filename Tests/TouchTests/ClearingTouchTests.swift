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
        let screen = Screen(worksheet: worksheet, opening: ["7", "8-x", "9-x"], opensMenus: true)
        screen.selectLine()
        screen.press("Delete")
        XCTAssertTrue(screen.line("9 minus x").waitForNonExistence(timeout: Screen.patience), "Delete left the line")
        screen.press("Undo")
        screen.expect(screen.line("9 minus x"), "Undo gives the line back")
        screen.press(Screen.menu, "Clear worksheet")
        screen.expect(screen.text("This removes 3 lines."), "it is asked first, with how many lines go")
        screen.press("Cancel")
        screen.expect(screen.line("7"), "Cancel leaves the lines")
        screen.press(Screen.menu, "Clear worksheet", "Clear")
        XCTAssertTrue(screen.line("7").waitForNonExistence(timeout: Screen.patience), "Clear left the lines")
        screen.press("Undo")
        for line in ["7", "8 minus x", "9 minus x"] { screen.expect(screen.line(line), "Undo gives back \(line)") }
        screen.press(Screen.menu, "Help")
        screen.expect(screen.text("Help"), "Help is in the menu")
    }

    /// With nothing in the worksheet, what can be typed is said and Help is a tap away.
    func testAnEmptyWorksheetSaysWhatCanBeTypedUntilTheFirstKeyAndItsHelpOpens() {
        let screen = Screen(worksheet: worksheet, opening: [])
        let words = "Type a sum, or an equation to solve."
        screen.expect(screen.text(words), "an empty worksheet says what can be typed")
        let empty = screen.app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Expression'"))
        let line = empty.firstMatch.frame
        screen.press("Help")
        screen.expect(screen.app.navigationBars["Help"], "Help opens")
        screen.press("Close")
        screen.press("2")
        XCTAssertTrue(screen.text(words).waitForNonExistence(timeout: Screen.patience), "A key left what was said")
        XCTAssertEqual(screen.line("2").frame.midY, line.midY, accuracy: 1, "The line moved")
        screen.press("backspace")
        screen.expect(screen.text(words), "the line emptied is an empty worksheet")
    }

    /// To look for something in the app has every row of its list made, and a list
    /// with its rows made was not left empty. So what is touched is looked for in
    /// a first run, and the second is touched where it was, with nothing looked for
    /// until the worksheet is cleared and typed on.
    func testWhatIsTypedIsSeenOnceAWorksheetLongerThanTheScreenIsCleared() {
        let screen = Screen(worksheet: worksheet, opening: (1...24).map { "\($0)+1" }, opensMenus: true)
        var touches = [CGVector]()
        func note(_ name: String) {
            screen.expect(screen.key(name), "\(name) is there to be touched")
            touches.append(CGVector(dx: screen.key(name).frame.midX, dy: screen.key(name).frame.midY))
        }
        note(Screen.menu)
        screen.press(Screen.menu)
        note("Clear worksheet")
        screen.press("Clear worksheet")
        note("Clear")
        screen.press("Cancel")
        note("7")
        let app = Screen.launched(on: worksheet, opening: [], opensMenus: true)
        for touch in touches { app.coordinate(withNormalizedOffset: .zero).withOffset(touch).tap() }
        screen.expect(screen.line("7"), "what is typed once the worksheet is cleared is seen")
        XCTAssertTrue(screen.line("7").isHittable, "The line is not on screen")
        XCTAssertFalse(screen.line("24 plus 1").exists, "Clear left the lines")
    }
}
