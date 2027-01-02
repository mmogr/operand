import XCTest

/// Systems typed with the key of the brace, solved from the button at the end of the line,
/// and undone.
@MainActor final class SolvedSystemTouchTests: TouchTestCase {
    private func type(_ rows: [String]..., in screen: Screen) {
        screen.press("Calculus", "system of equations")
        for (index, row) in rows.enumerated() {
            if index == 1 { screen.press("next slot") }
            if index > 1 { screen.press("system of equations") }
            for key in row { screen.press(key) }
        }
    }

    /// Undo takes the solved line away whole, and leaves the system as it was typed.
    private func expectUndone(_ solved: XCUIElement, of system: String, in screen: Screen) {
        screen.press("Undo")
        XCTAssertTrue(solved.wait(for: \.exists, toEqual: false, timeout: Screen.patience), "It is still solved")
        XCTAssertTrue(screen.line(beginning: system).exists, "The system went with it")
    }

    func testASystemOfTwoIsSolvedTurnedAndUndone() {
        let screen = Screen(worksheet: worksheet)
        type(
            ["x", "plus", "y", "equals", "Basic", "square root", "2", "next slot"],
            ["x", "minus", "y", "equals", "1"], in: screen)
        screen.press(Screen.tools)
        // What VoiceOver reads of the tool says what it finds.
        screen.expect(screen.key("Solve for x and y"), "the first tool solves for x and y")
        screen.press("Solve for x and y")
        let exact = "start fraction, 1 plus the square root of 2, over 2, end fraction"
        let answer = screen.answer(beginning: "x equals \(exact), y equals ")
        screen.expect(answer, "the system is solved")
        XCTAssertTrue(screen.text("Solve for x and y").exists, "The line does not say what it is solved for")
        // The tools are still beside the line, and the answer is in view and takes a touch.
        XCTAssertTrue(answer.isHittable, "The answer is not in view")
        answer.tap()
        let rounded = screen.answer(
            "x approximately 1 point 2 0 7 1 0 6 7 8 1, y approximately 0 point 2 0 7 1 0 6 7 8 1 2")
        screen.expect(rounded, "the answer is turned to its decimals")
        expectUndone(rounded, of: "System of 2 ", in: screen)
    }

    func testASystemOfThreeIsSolvedAndUndone() {
        let screen = Screen(worksheet: worksheet)
        type(
            ["x", "plus", "y", "equals", "3"], ["y", "equals", "2"],
            ["Letters", "z", "Calculus", "equals", "x", "plus", "y"], in: screen)
        screen.press(Screen.tools, "Solve for x, y and z")
        let answer = screen.answer("x equals 1, y equals 2, z equals 3")
        screen.expect(answer, "the system is solved")
        expectUndone(answer, of: "System of 3 ", in: screen)
    }

    /// The letters are chosen above the keypad, where each is a key that says whether it is on.
    func testASystemIsSolvedForOtherLetters() { solveForOtherLetters(textIsLargest: false) }

    func testAtTheLargestTextASystemIsSolvedForOtherLetters() { solveForOtherLetters(textIsLargest: true) }

    private func solveForOtherLetters(textIsLargest: Bool) {
        let screen = Screen(worksheet: worksheet, textIsLargest: textIsLargest)
        type(["x", "plus", "y", "equals", "3"], ["x", "minus", "y", "equals", "1"], in: screen)
        screen.press("Letters", "a", "Calculus", Screen.tools)
        screen.expect(screen.key("other letters"), "other letters can be chosen")
        screen.press("other letters")
        screen.expect(screen.selected("letter x"), "x is on")
        XCTAssertTrue(screen.selected("letter y").exists && !screen.selected("letter a").exists, "Not x and y")
        XCTAssertFalse(screen.key("system of equations").isEnabled, "A key would type into the line")
        screen.press("letter y", "letter a")
        screen.expect(screen.key("Solve for x and a"), "it says what it is solved for")
        screen.press("Solve for x and a")
        screen.expect(screen.text("Solve for x and a"), "the line is added")
        XCTAssertFalse(screen.key("letter x").exists, "The letters are still asked for")
        // The system is as tall as the lines have room for in the largest text.
        let answer = screen.answer(beginning: "x equals 3 minus y, a equals")
        screen.expect(answer, "the system is solved")
        XCTAssertTrue(answer.isHittable, "The answer is not in view")
    }
}
