import XCTest

/// Solutions that do not fit on one row are on rows of their own, and all of them
/// turn at a tap.
@MainActor final class SolutionsTouchTests: TouchTestCase {
    /// Solves `x` to the power of `exponent` equals 2, and gives the solutions.
    private func solve(power exponent: String, on screen: Screen) -> XCUIElement {
        screen.press("x", "power", exponent, "next slot", "equals", "2", Screen.tools, "badge Solve for x")
        let answer = screen.answer(beginning: "x equals")
        screen.expect(answer, "the equation is solved")
        return answer
    }

    /// Taps an answer near its top, as its middle can be beneath the keypad.
    private func tapTheTop(of answer: XCUIElement) {
        answer.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 40, dy: 20)).tap()
    }

    func testTwoSolutionsTooWideForARowEachHaveOneAndATapTurnsBoth() {
        let screen = Screen(worksheet: worksheet, textIsLargest: true)
        let exact = solve(power: "2", on: screen)
        // Whether an answer is wider than its row is not said, so its height is what
        // says that there are two rows.
        XCTAssertGreaterThan(exact.frame.height, 2 * screen.key("7").frame.height, "The two are on one row")
        XCTAssertLessThanOrEqual(exact.frame.maxX, screen.app.frame.maxX, "They are past the screen's edge")
        tapTheTop(of: exact)
        let decimals = screen.answer(beginning: "x approximately")
        screen.expect(decimals, "a tap turns both to their decimals")
        XCTAssertGreaterThan(decimals.frame.height, 2 * screen.key("7").frame.height, "The decimals are on one row")
        tapTheTop(of: decimals)
        screen.expect(exact, "a tap turns them back")
    }

    /// Whether `line` comes to be wholly in the lines' own space, but for what a place is
    /// rounded by.
    private func comesIntoView(_ line: XCUIElement, on screen: Screen) -> Bool {
        let lines = screen.app.scrollViews.firstMatch.frame.insetBy(dx: 0, dy: -0.5)
        let isInView = NSPredicate { _, _ in MainActor.assumeIsolated { line.exists && lines.contains(line.frame) } }
        let came = XCTNSPredicateExpectation(predicate: isInView, object: nil)
        return XCTWaiter.wait(for: [came], timeout: 5) == .completed
    }

    /// Seven rows are taller than the space over the keypad.
    func testManySolutionsLeaveTheirLineInView() {
        let screen = Screen(worksheet: worksheet)
        let answer = solve(power: "7", on: screen)
        let lines = screen.app.scrollViews.firstMatch.frame
        XCTAssertGreaterThan(answer.frame.height, lines.height, "Seven solutions fit, so this shows nothing")
        let line = screen.app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Expression'"))
            .allElementsBoundByIndex.last
        XCTAssertTrue(line.map { comesIntoView($0, on: screen) } == true, "The line solved is not in view")
        let count = answer.frame.minY
        XCTAssertLessThan(count, lines.maxY - screen.key("7").frame.height, "How many there are is out of view")
        XCTAssertGreaterThan(count, screen.key("trash").frame.maxY, "The tools are over how many there are")
    }

    /// The solutions of a line beneath the edited one, which come as what is typed
    /// gives n its value, leave the edited line in view, with the list at its end.
    func testSolutionsBeneathTheEditedLineLeaveItInView() {
        let screen = Screen(worksheet: worksheet, opening: ["1", "2", "3", "n:", "x^7=n"])
        screen.press(Screen.tools, "badge Solve for x")
        screen.line("n is defined as").place(across: 0.95).tap()
        screen.press("2")
        screen.expect(screen.answer(beginning: "x equals"), "the equation is solved")
        XCTAssertTrue(comesIntoView(screen.line("n is defined as 2"), on: screen), "The edited line is not in view")
    }
}
