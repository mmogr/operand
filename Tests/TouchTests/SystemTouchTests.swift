import XCTest

/// A system typed from its first row to its tenth with the key of the brace, which the
/// test puts on the keypad. The row that is typed is in view all the while, and the tools
/// are not over it.
@MainActor final class SystemTouchTests: TouchTestCase {
    func testASystemOfTwoAndOfTenAreTypedWithTheRowThatIsTypedInView() { typeASystem(textIsLargest: false) }

    /// Ten rows are then taller than the lines' space.
    func testAtTheLargestTextSizeTheRowOfASystemThatIsTypedIsInView() { typeASystem(textIsLargest: true) }

    private func typeASystem(textIsLargest: Bool) {
        let screen = Screen(worksheet: worksheet, textIsLargest: textIsLargest, hasBrace: true)
        screen.press("Calculus", "system of equations")
        let blank = screen.line(beginning: "System of 2 ")
        screen.expect(blank, "the key gives two rows")
        expectInView(1, of: 2, blank, in: screen)
        XCTAssertGreaterThanOrEqual(
            blank.frame.minY, screen.app.scrollViews.firstMatch.frame.minY - 0.5, "The first row is cut off")
        screen.press("x", "equals", "1", "next slot")
        for row in 2...10 {
            if row > 2 { screen.press("system of equations") }
            let system = screen.line(beginning: "System of \(row) ")
            screen.expect(system, "the key gives row \(row)")
            expectInView(row, of: row, system, in: screen)
            // The rows after the second hold less, as each key is a second or so.
            screen.press("x", "equals")
            if row == 2 { screen.press("2") }
        }
        XCTAssertFalse(screen.key("system of equations").isEnabled, "A system of ten is offered another row")
        let system = screen.line(beginning: "System of 10 ")
        expectInView(10, of: 10, system, in: screen)
        // Halfway down ten rows of the largest text is off the screen, and it is not.
        let (button, lines) = (screen.key(Screen.tools).frame, screen.app.scrollViews.firstMatch.frame)
        XCTAssertGreaterThanOrEqual(button.minY, lines.minY - 0.5, "The button for the tools is off the screen")
        XCTAssertLessThanOrEqual(button.maxY, lines.maxY + 0.5, "The button for the tools is off the screen")
        screen.press(Screen.tools)
        let tool = screen.key("matrix Remove row")
        screen.expect(tool, "a row can be removed")
        XCTAssertFalse(tool.frame.minY...tool.frame.maxY ~= middle(10, of: 10, system).lowerBound, "The tools hide it")
        XCTAssertFalse(tool.frame.minY...tool.frame.maxY ~= middle(10, of: 10, system).upperBound, "The tools hide it")
    }

    /// Where the middle half of `row` is, of a system of `count` which are as tall as each
    /// other: what is around the maths is counted in, and may be past an edge.
    private func middle(_ row: Int, of count: Int, _ system: XCUIElement) -> ClosedRange<Double> {
        // The maths takes a touch 9 points beneath itself.
        let (top, height) = (system.frame.minY, (system.frame.height - 9) / Double(count))
        return top + (Double(row) - 0.75) * height...top + (Double(row) - 0.25) * height
    }

    /// Whether the middle of `row` is between the top of the lines' space and the keypad.
    private func expectInView(_ row: Int, of count: Int, _ system: XCUIElement, in screen: Screen) {
        let list = screen.app.scrollViews.firstMatch.frame
        let foot = min(list.maxY, screen.key("definite integral").frame.minY)
        func isInView() -> Bool {
            let place = middle(row, of: count, system)
            return place.lowerBound >= list.minY && place.upperBound <= foot
        }
        let end = Date.now + Screen.patience
        while !isInView(), Date.now < end {}
        XCTAssertTrue(
            isInView(),
            "Row \(row) of \(count), at \(middle(row, of: count, system)), is not in \(list.minY)...\(foot)")
    }
}
