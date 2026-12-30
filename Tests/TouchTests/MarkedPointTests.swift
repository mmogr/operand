import XCTest

/// What a touch takes from a point marked on the graph to the lines.
extension GraphTouchTests {
    func testAMarkedPointIsTakenToTheLinesByItsButtonAndByADrop() {
        let screen = Screen(worksheet: worksheet, opening: ["1-x"])
        screen.selectLine()
        screen.press("badge Plot")
        let dot = screen.dot("Root, x 1")
        screen.expect(dot, "the curve's root is marked")
        dot.place(across: 0.5).tap()
        let label = screen.pointLabel("Root")
        screen.expect(label, "a tap on the dot shows its label")
        let point = screen.line("open bracket 1 comma 0 close bracket")
        screen.press("Add to worksheet")
        screen.expect(point, "the button puts the point in a line")
        screen.press("Undo")
        XCTAssertTrue(point.waitForNonExistence(timeout: Screen.patience), "One undo did not take the line away")
        firstDrop(
            of: label, on: screen.line("1 minus x"), brings: point, "a drop on the lines puts the point in a line")
        screen.expect(screen.graph("1 curve"), "the graph stays")
    }
}
