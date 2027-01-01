import XCTest

/// What a pinch and a double tap do with the graph's window. How far the window
/// reaches is read from what the graph says to VoiceOver, each end to a hundredth
/// or so of its span, and the place between the fingers from where the dot of a
/// marked point is.
extension GraphTouchTests {
    /// A parabola with one marked point, its lowest, at 3 across and 3 up: away
    /// from the middle of the starting window both ways, and from its edges.
    private static let parabola = "x*x-6*x+12"

    /// The app on the parabola's graph, and the dot of the curve's lowest point.
    private func graphOfTheParabola() -> (screen: Screen, dot: XCUIElement) {
        let screen = Screen(worksheet: worksheet, opening: [Self.parabola], plotted: true)
        screen.graphButton.tap()
        screen.expect(screen.graph("1 curve"), "the graph draws the curve")
        screen.expect(screen.dot("Minimum, x 3"), "the curve's lowest point is marked")
        return (screen, screen.dot("Minimum, x 3"))
    }

    /// The app is held up for a second from the finger's touch of the graph, as a
    /// busy one is, so the drag is over by the time it is told of it. The finger rests
    /// before it lifts, and the last step of it is one the app may not be told of.
    func testADragOfTheGraphWhileTheAppIsHeldUpMovesItAsFarAsTheFinger() throws {
        let screen = Screen(worksheet: worksheet, opening: [Self.parabola], plotted: true, heldUp: 1)
        screen.graphButton.tap()
        let graph = screen.graph("1 curve")
        screen.expect(graph, "the graph draws the curve")
        // Away from the curve, which a finger held on it traces.
        let start = graph.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.8))
        start.press(
            forDuration: 0, thenDragTo: start.withOffset(CGVector(dx: 100, dy: 0)), withVelocity: 600,
            thenHoldForDuration: 0.2)
        let said = try XCTUnwrap(graph.value as? String, "The graph says nothing").replacing("minus ", with: "-")
        let from = try XCTUnwrap(said.firstMatch(of: /x from (\S+) to/).flatMap { Double($0.1) }, "It says \(said)")
        let moved = (-10 - from) / 20 * graph.frame.width
        XCTAssertTrue(75...92 ~= moved, "A drag of 100 points moved the graph by \(moved)")
    }

    /// How far the graph's window reaches across and upward, as the graph says it.
    private func reach(of graph: XCUIElement) throws -> (across: Double, upward: Double) {
        let said = try XCTUnwrap(graph.value as? String, "The graph says nothing")
        let window = said.replacing("minus ", with: "-").firstMatch(of: /from (\S+) to (\S+), y from (\S+) to (\S+)\./)
        let ends = try XCTUnwrap(window, "The graph says no window: \(said)")
        let numbers = try [ends.1, ends.2, ends.3, ends.4].map { try XCTUnwrap(Double($0), "The graph says \(said)") }
        return (numbers[1] - numbers[0], numbers[3] - numbers[2])
    }

    /// The dot is where its point is drawn, so one that is where it was after a
    /// pinch is a place that stayed.
    private func expect(_ dot: XCUIElement, at place: CGRect, _ when: String, line: UInt = #line) {
        XCTAssertTrue(dot.exists, "The place between the fingers left the graph \(when)", line: line)
        let now = dot.frame
        XCTAssertEqual(now.midX, place.midX, accuracy: 4, "The place between the fingers moved \(when)", line: line)
        XCTAssertEqual(now.midY, place.midY, accuracy: 4, "The place between the fingers moved \(when)", line: line)
    }

    /// XCTest puts the fingers either side of the middle of the dot's own element,
    /// 44 points square, which is where the point is. It did not with the graph's:
    /// there the place between them was 21 points right of the middle. On an
    /// element the dot's size it refuses a scale over 3.4 or under 0.29. The system
    /// takes the first of the fingers' way to see that they pinch, and as they come
    /// together they are a third nearer before it does: on a fast Mac the window
    /// scaled by 2.8 and by 1.9 where they asked for 3 and for 2.9. The least that
    /// passes is well under those, as a slow app is not told of a finger's last
    /// places, and the most is what they asked and a tenth.
    func testAPinchScalesTheGraphAboutThePlaceBetweenTheFingers() throws {
        let (screen, dot) = graphOfTheParabola()
        let graph = screen.graph("1 curve")
        let (start, place) = (try reach(of: graph), dot.frame)
        let fromMiddle = hypot(place.midX - graph.frame.midX, place.midY - graph.frame.midY)
        XCTAssertGreaterThan(fromMiddle, 40, "The dot is at the middle of the graph, where any zoom leaves it")
        dot.pinch(withScale: 3, velocity: 1)
        let near = try reach(of: graph)
        XCTAssertTrue(1.4...3.3 ~= start.across / near.across, "Fingers moved apart show \(near) of \(start)")
        XCTAssertEqual(near.upward / near.across, start.upward / start.across, accuracy: 0.03, "The units are unlike")
        expect(dot, at: place, "as they moved apart")
        dot.pinch(withScale: 0.35, velocity: -0.5)
        let far = try reach(of: graph)
        XCTAssertTrue(1.25...3.2 ~= far.across / near.across, "Fingers moved together show \(far) after \(near)")
        XCTAssertEqual(far.upward / far.across, start.upward / start.across, accuracy: 0.03, "The units are unlike")
        expect(dot, at: place, "as they moved together")
    }

    /// The taps are in a corner of the graph, away from the curve and its dot.
    func testADoubleTapShowsTheStartingWindowAfterADragAndAfterAPinch() throws {
        let (screen, dot) = graphOfTheParabola()
        let graph = screen.graph("1 curve")
        let start = try XCTUnwrap(graph.value as? String, "The graph says nothing")
        XCTAssertTrue(start.hasPrefix("x from minus 10 to 10, "), "The graph starts on \(start)")
        let corner = graph.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.9))
        graph.place(across: 0.3).drag(to: graph.place(across: 0.6), speed: 200)
        XCTAssertNotEqual(graph.value as? String, start, "A drag did not move the window")
        corner.doubleTap()
        screen.expect(screen.graph(start), "a double tap shows the starting window after a drag")
        dot.pinch(withScale: 3, velocity: 1)
        XCTAssertNotEqual(graph.value as? String, start, "A pinch did not scale the window")
        corner.doubleTap()
        screen.expect(screen.graph(start), "a double tap shows the starting window after a pinch")
    }
}
