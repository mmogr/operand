import XCTest

/// What a touch does with the button at the end of the edited line and the
/// bubble of tools beside it.
@MainActor final class ToolsTouchTests: TouchTestCase {
    /// Whether the bubble's tool `name` is on screen beside `line` and over none of
    /// it, nor the keys, within the lines' own space.
    private func expectBeside(_ line: XCUIElement, _ name: String, isAbove: Bool, in screen: Screen) {
        let tool = screen.key(name)
        screen.expect(tool, "\(name) is offered")
        screen.expectTouch(on: tool, "\(name) takes no touch")
        let (frame, row) = (settledFrame(of: tool), line.frame)
        if isAbove {
            XCTAssertLessThanOrEqual(frame.maxY, row.minY, "\(name) is not above the line")
            XCTAssertGreaterThan(frame.maxY, row.minY - 30, "\(name) is far from the line")
        } else {
            XCTAssertGreaterThanOrEqual(frame.minY, row.maxY, "\(name) is not beneath the line")
            XCTAssertLessThan(frame.minY, row.maxY + 30, "\(name) is far from the line")
        }
        XCTAssertGreaterThanOrEqual(frame.minY, screen.app.scrollViews.firstMatch.frame.minY)
        XCTAssertLessThanOrEqual(frame.maxY, screen.key("7").frame.minY - 2 * 54, "\(name) is over the keys")
        XCTAssertGreaterThan(frame.height, Self.leastHeight)
    }

    /// A tool is 44 points high, or a little less as a sum of thirds of a point.
    private static let leastHeight = 43.9

    /// Where `tool` stays once its bubble, which grows as it comes, has its full
    /// size: the same place twice, and high enough to be touched. An app that is held
    /// up can give the same place twice as the bubble grows, but then it is too low.
    /// One that never is high enough is given as it is after `Screen.patience`.
    private func settledFrame(of tool: XCUIElement) -> CGRect {
        let end = Date.now + Screen.patience
        var (last, frame) = (CGRect.null, tool.frame)
        // The system can tell of one place in two ways, a trifle apart.
        func isAt(_ other: CGRect) -> Bool {
            other.insetBy(dx: -0.01, dy: -0.01).contains(frame) && frame.insetBy(dx: -0.01, dy: -0.01).contains(other)
        }
        while !(isAt(last) && frame.height > Self.leastHeight), Date.now < end { (last, frame) = (frame, tool.frame) }
        return frame
    }

    /// The lines above the edited one go up for the bubble, which is over none of
    /// them, and come back as it goes; that line and its answer do not move.
    func testTheButtonSelectsTheLineAndAToolAddsItsLineAndTheLineStays() {
        let screen = Screen(worksheet: worksheet, opening: ["11", "12-x", "x*3-9"])
        screen.expectAnswers(3)
        let (first, second, line) = (screen.line("11"), screen.line("12 minus x"), screen.line("x times 3 minus 9"))
        // In thousandths of a point: the system can tell of one place as 198 points and
        // as 197.99999999999997 once the list is laid out again.
        func places() -> [[Double]] {
            [first, second, line, screen.answer(beginning: "3 x")].map(\.frame)
                .map { frame in
                    [frame.minX, frame.minY, frame.width, frame.height].map { (Double($0) * 1000).rounded() }
                }
        }
        audit(screen, "the lines and the keypad")
        let before = places()
        let button = screen.key(Screen.tools)
        // A sum of thirds of a point can be a little less than 44.
        XCTAssertGreaterThan(min(button.frame.width, button.frame.height), 43.9)
        XCTAssertFalse(button.frame.intersects(line.frame), "The line is under its button")
        button.tap()
        screen.expect(screen.selected("path line"), "the button selects the whole line")
        XCTAssertFalse(button.exists, "The button is there with the line selected")
        expectBeside(line, "badge Plot", isAbove: true, in: screen)
        XCTAssertEqual(places()[2...3], before[2...3], "The line moved as the bubble came")
        for above in [first, second] {
            // A place is a sum of thirds of a point.
            XCTAssertLessThan(above.frame.maxY, screen.key("badge Plot").frame.minY + 0.5, "The bubble is over a line")
            screen.expectTouch(on: above, "A line above the bubble takes no touch")
        }
        audit(screen, "a line's tools")
        second.tap()
        XCTAssertFalse(screen.key("badge Plot").exists, "A tap on another line left the bubble")
        XCTAssertEqual(places()[0...2], before[0...2], "The lines are not back once the bubble went")
        line.tap()
        button.tap()
        screen.press("badge Factor")
        screen.expect(screen.text("Factor"), "a tool adds its line")
        screen.press("7")
        screen.expect(screen.line("7"), "a key takes the place of the line selected")
        XCTAssertFalse(screen.key("badge Plot").exists, "A key left the bubble")
        screen.expect(button, "the button is back once nothing is selected")
    }

    /// A definition of nothing is refused, and its tools are its path and Delete. A
    /// tap where the line above it then is edits that line.
    func testATapOnTheLineAboveADefinitionOfNothingIsNotATool() {
        let screen = Screen(worksheet: worksheet, opening: ["11", "12-x"])
        screen.expectAnswers(2)
        screen.press("execute", "y", "defined as", Screen.tools)
        screen.expect(screen.key("Delete"), "a definition of nothing has its tools")
        let above = screen.line("12 minus x")
        screen.expectTouch(on: above, "The bubble is over the line above")
        above.tap()
        XCTAssertTrue(screen.key("Delete").waitForNonExistence(timeout: Screen.patience), "The tools are still there")
        screen.press("7")
        screen.expect(screen.line(holding: "7"), "the line touched is the one the keys edit")
    }

    /// Every tool is in the menu the dots at the bubble's end open. It is the one menu
    /// the tests open with the system's animation, as a person sees it.
    func testAToolPastTheEndOfTheBubbleIsInItsMenu() {
        let screen = Screen(worksheet: worksheet, opening: ["12-x"])
        screen.expectAnswers(1)
        screen.press(Screen.tools, "all tools")
        for tool in ["Plot", "Differentiate by x", "line", "Delete"] {
            screen.expect(screen.app.buttons[tool].firstMatch, "\(tool) is in the menu")
        }
        screen.app.buttons["Substitute for x"].firstMatch.tap()
        screen.expect(screen.key("Cancel"), "a tool of the menu does what it does in the bubble")
    }

    /// The first line has no room above it. Scrolled off the screen, it takes its
    /// bubble with it.
    func testTheBubbleIsBeneathTheFirstLineAndGoesWithItsLineAsTheLinesScroll() {
        let screen = Screen(worksheet: worksheet, opening: (11...25).map(String.init) + ["7-x"])
        let list = screen.app.scrollViews.firstMatch
        screen.expectEditedLineAnswered()
        screen.press(Screen.tools)
        let middle = list.place(across: 0.5)
        func drag(by points: Double) { middle.drag(to: middle.withOffset(CGVector(dx: 0, dy: points)), speed: 1000) }
        for _ in 0..<8 where !screen.line("11").isHittable { drag(by: 150) }
        XCTAssertFalse(screen.key("badge Plot").exists, "The bubble is on screen without its line")
        for _ in 0..<8 where !screen.key("badge Plot").exists { drag(by: -150) }
        expectBeside(screen.line("7 minus x"), "badge Plot", isAbove: true, in: screen)
        for _ in 0..<8 where !screen.line("11").isHittable { drag(by: 150) }
        let line = screen.line("11")
        line.tap()
        let before = line.frame
        screen.press(Screen.tools)
        expectBeside(line, "path number", isAbove: false, in: screen)
        XCTAssertEqual(line.frame, before, "The line moved as the bubble came")
    }

    func testASlotsSuggestionComesByItselfAndFillsTheSlot() {
        let screen = Screen(worksheet: worksheet)
        screen.press("Calculus", "definite integral")
        expectBeside(screen.line(holding: "integral"), "suggestion 0", isAbove: true, in: screen)
        screen.press("suggestion 0")
        XCTAssertTrue(
            screen.key("suggestion 0").waitForNonExistence(timeout: Screen.patience), "The slot is filled and offered")
        screen.expect(screen.line(holding: "from 0 to"), "the suggestion fills the slot")
        screen.press("next slot", "infinity")
        screen.expect(screen.line(holding: "from 0 to infinity"), "the next slot is filled with a key")
    }

    func testARowIsAddedToAMatrixFromTheButtonAndTheWholeLineIsSelectedThere() {
        let screen = Screen(worksheet: worksheet)
        screen.press("Calculus", "matrix")
        screen.expect(screen.line(holding: "the 2 by 2 matrix"), "the key gives a matrix")
        XCTAssertFalse(screen.key("matrix Add row").exists, "The edits of a matrix come by themselves")
        screen.press(Screen.tools)
        expectBeside(screen.line(holding: "matrix"), "matrix Add row", isAbove: true, in: screen)
        screen.press("matrix Add row")
        screen.expect(screen.line(holding: "the 3 by 2 matrix"), "a row is added")
        screen.press("matrix Add column")
        screen.expect(screen.line(holding: "the 3 by 3 matrix"), "the edits stay for a column")
        screen.press("7")
        XCTAssertFalse(screen.key("matrix Add row").exists, "A key left the edits")
        screen.press(Screen.tools, "select line")
        screen.expect(screen.selected("path matrix"), "the last of them selects the whole line")
    }

    /// Every tool can be reached: those that do not fit scroll, short of the dots that
    /// open their menu, and Delete does not. No line is under them.
    func testAtTheLargestTextSizeEveryToolIsReached() {
        let screen = Screen(worksheet: worksheet, opening: ["1-x", "3-x"], textIsLargest: true)
        screen.expectAnswers(2)
        screen.press(Screen.tools)
        expectBeside(screen.line("3 minus x"), "badge Plot", isAbove: true, in: screen)
        screen.expectTouch(on: screen.key("Delete"), "Delete is out of reach")
        let end = screen.key("path line")
        let (line, bubble) = (screen.line("3 minus x"), screen.key("badge Plot").frame)
        let start = line.place(across: 0).withOffset(CGVector(dx: 30, dy: bubble.midY - line.frame.midY))
        for _ in 0..<20 where !end.isHittable {
            start.withOffset(CGVector(dx: 120, dy: 0)).drag(to: start, speed: 600)
        }
        screen.expectTouch(on: end, "The end of the tools is not reached")
        screen.expectTouch(on: screen.key("Delete"), "Delete scrolled away")
        // Why it does not read is beneath it, and the two are as tall as the list.
        screen.press("x", "brackets", "3", Screen.tools)
        let refused = screen.line("x open bracket 3 close bracket").frame
        screen.expect(screen.key("path line"), "a line that is refused has its tools")
        XCTAssertGreaterThanOrEqual(screen.key("Delete").frame.minY, refused.maxY, "The tools are over their line")
        // The maths takes a touch 9 points beneath itself, and the words take none.
        XCTAssertGreaterThanOrEqual(screen.text(beginning: "Put × after x").frame.minY, refused.maxY - 9)
    }
}
