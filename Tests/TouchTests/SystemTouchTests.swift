import XCTest

/// A system typed from its first row to its tenth with the key of the brace, which the
/// test puts on the keypad. The row that is typed is in view all the while.
@MainActor final class SystemTouchTests: TouchTestCase {
    func testASystemOfTwoAndOfTenAreTypedWithTheRowThatIsTypedInView() { typeASystem(textIsLargest: false) }

    /// Ten rows are then taller than the lines' space.
    func testAtTheLargestTextSizeTheRowOfASystemThatIsTypedIsInView() { typeASystem(textIsLargest: true) }

    private func typeASystem(textIsLargest: Bool) {
        let screen = Screen(worksheet: worksheet, textIsLargest: textIsLargest, hasBrace: true)
        screen.press("Calculus", "x", "equals", "1")
        for row in 2...10 {
            screen.press("system of equations")
            let system = screen.line(beginning: "System of \(row) ")
            screen.expect(system, "the key gives row \(row)")
            expectInView(row, of: row, system, in: screen)
            // The rows after the second hold less, as each key is a second or so.
            screen.press("x", "equals")
            if row == 2 { screen.press("2") }
        }
        XCTAssertFalse(screen.key("system of equations").isEnabled, "A system of ten is offered another row")
        expectInView(10, of: 10, screen.line(beginning: "System of 10 "), in: screen)
    }

    /// Whether `row` of a system of `count`, which are as tall as each other, is between
    /// the top of the lines' space and the keypad: the middle half of it, as what is
    /// around the maths is counted in, and may be past the edge.
    private func expectInView(_ row: Int, of count: Int, _ system: XCUIElement, in screen: Screen) {
        let list = screen.app.scrollViews.firstMatch.frame
        let foot = min(list.maxY, screen.key("definite integral").frame.minY)
        func place() -> ClosedRange<Double> {
            // The maths takes a touch 9 points beneath itself.
            let (top, height) = (system.frame.minY, (system.frame.height - 9) / Double(count))
            return top + (Double(row) - 0.75) * height...top + (Double(row) - 0.25) * height
        }
        func isInView() -> Bool { list.minY...foot ~= place().lowerBound && list.minY...foot ~= place().upperBound }
        let end = Date.now + Screen.patience
        while !isInView(), Date.now < end {}
        XCTAssertTrue(isInView(), "Row \(row) of \(count), at \(place()), is not in \(list.minY)...\(foot)")
    }
}
