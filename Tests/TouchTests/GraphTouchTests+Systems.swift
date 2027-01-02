import XCTest

/// A system of equations on the graph, by touch.
extension GraphTouchTests {
    /// Plot is beside Solve. Each row is in the legend, and where they cross is a mark whose
    /// label takes the place to the lines.
    func testASystemIsPlottedWithItsCrossingMarked() {
        let screen = Screen(worksheet: worksheet)
        screen.press("Calculus", "system of equations", "x", "plus", "y", "equals", "3", "next slot")
        screen.press("x", "minus", "y", "equals", "1")
        screen.press(Screen.tools)
        screen.expect(screen.key("Solve for x and y"), "the system can be solved")
        screen.press("badge Plot")
        screen.expect(screen.legend("x plus y equals 3"), "the first row is in the legend")
        screen.expect(screen.legend("x minus y equals 1"), "the second row is in the legend")
        XCTAssertTrue(screen.graph("2 curves").exists, "The graph does not say that it draws two curves")
        let dot = screen.dot("Intersection, x 2")
        screen.expect(dot, "the crossing is marked")
        dot.place(across: 0.5).tap()
        screen.expect(screen.pointLabel("Intersection"), "a tap on the mark shows its label")
        let point = screen.line("open bracket 2 comma 1 close bracket")
        screen.press("Add to worksheet")
        screen.expect(point, "the button puts the crossing in a line")
        screen.press("Undo")
        XCTAssertTrue(point.waitForNonExistence(timeout: Screen.patience), "One undo did not take the line away")
        screen.press("Undo")
        XCTAssertTrue(dot.waitForNonExistence(timeout: Screen.patience), "The system is still on the graph")
        XCTAssertTrue(screen.line(beginning: "System of 2 ").exists, "The system went with its curves")
    }
}
