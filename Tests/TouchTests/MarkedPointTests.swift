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

    /// Half of x² less 2, with four names in it. Its lowest point is 2 beneath the
    /// axis, so it is in view in a graph as short as four sliders leave.
    private static let halfParabola = "0.5*x*x-a*b-c*d"

    /// Four sliders and as many lines leave the graph little. Each root of its curve,
    /// and its lowest point, is touched, and is still in sight beside its label.
    func testTheLabelOfAMarkedPointIsNotOverIt() {
        let screen = Screen(
            worksheet: worksheet, opening: ["a:1", "b:1", "c:1", "d:1", Self.halfParabola],
            plotting: [Self.halfParabola])
        screen.expectAnswers(5)
        screen.graphButton.tap()
        for (name, title) in [("Root, x 2", "Root"), ("Root, x minus 2", "Root"), ("Minimum, x 0", "Minimum")] {
            let dot = screen.dot(name)
            screen.expect(dot, "\(name) is marked")
            let place = dot.frame
            dot.place(across: 0.5).tap()
            let label = screen.pointLabel(title)
            screen.expect(label, "a tap on the dot shows its label")
            let seen = CGRect(x: place.midX, y: place.midY, width: 0, height: 0).insetBy(dx: -6, dy: -6)
            XCTAssertFalse(label.frame.intersects(seen), "The label is over \(name)")
            XCTAssertFalse(screen.key("Add to worksheet").frame.intersects(seen), "The button is over \(name)")
            screen.graph.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.96)).tap()
            XCTAssertTrue(label.waitForNonExistence(timeout: Screen.patience), "A tap beside it did not close it")
        }
    }
}
