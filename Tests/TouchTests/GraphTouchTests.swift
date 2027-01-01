import XCTest

/// What a touch does with the graph, its sliders and what is put on it. They
/// run in a job of their own, `make test-ui-graph`, beside `make test-ui`.
@MainActor final class GraphTouchTests: TouchTestCase {
    func testPlotPlotsALine() {
        let screen = Screen(worksheet: worksheet)
        screen.press("1", "minus", "x")
        screen.selectLine()
        screen.press("badge Plot")
        screen.expect(screen.graph("1 curve"), "Plot opens the graph with the line's curve")
    }

    /// Two lines leave the graph more than the keypad had, down to the same foot, and
    /// are where they were once it is closed.
    func testTheGraphHasTheRoomFewLinesLeave() {
        let screen = Screen(worksheet: worksheet, opening: ["a:1", "x+a"], plotting: ["x+a"])
        screen.expectAnswers(2)
        let line = screen.line(holding: "a is defined as")
        let (keypad, before) = (screen.key("7").frame, line.frame)
        screen.graphButton.tap()
        screen.expect(screen.slider("a"), "the graph is open with its slider")
        settle(line)
        XCTAssertLessThan(line.frame.minY, before.minY - 40, "The lines left the graph no room")
        XCTAssertLessThan(screen.graph("x from").frame.minY, keypad.minY - 54 * 2, "The graph is no taller")
        screen.graphButton.tap()
        screen.expect(screen.key("7"), "the keypad is back")
        settle(line)
        XCTAssertEqual(line.frame.minY, before.minY, accuracy: 1, "The lines are not back over the keypad")
    }

    /// Waits until `element` is twice in one place.
    private func settle(_ element: XCUIElement) {
        var last = CGRect.null
        for _ in 0..<20 where last != element.frame { last = element.frame }
    }

    /// Seven curves are more than fit beneath the graph of a closed phone.
    func testADragAlongTheLegendBringsItsLastCurveIntoView() {
        let screen = Screen(
            worksheet: worksheet, opening: ["x", "2-x", "3-x", "4-x", "5-x", "6-x", "7-x"], plotted: true)
        screen.graphButton.tap()
        let graph = screen.graph("7 curves")
        screen.expect(graph, "the graph draws the seven curves")
        let (first, last) = (screen.legend("x"), screen.legend("7 minus x"))
        screen.expect(last, "the legend has the last curve")
        XCTAssertTrue(graph.frame.minX...graph.frame.maxX ~= first.frame.midX, "The first curve is not in view")
        XCTAssertGreaterThan(last.frame.midX, graph.frame.maxX, "The last curve is in view with no drag")
        for _ in 0..<4 where last.frame.midX > graph.frame.maxX {
            let row = graph.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0))
                .withOffset(CGVector(dx: 0, dy: last.frame.midY - graph.frame.minY))
            row.withOffset(CGVector(dx: graph.frame.width * 0.9, dy: 0))
                .drag(to: row.withOffset(CGVector(dx: graph.frame.width * 0.1, dy: 0)), speed: 400)
        }
        XCTAssertTrue(graph.frame.minX...graph.frame.maxX ~= last.frame.midX, "A drag did not scroll the legend")
        XCTAssertLessThan(first.frame.midX, graph.frame.minX, "The first curve is still in view")
        screen.expect(screen.graph("x from minus 10 to 10"), "the drag does not pan the graph")
    }

    func testPlotPlotsAnEquationInXAndY() {
        let screen = Screen(worksheet: worksheet)
        screen.press("x", "times", "y", "equals", "4")
        screen.selectLine(answered: false)
        screen.press("badge Plot")
        screen.expect(screen.graph("1 curve"), "the engine's values give the equation's curve")
    }

    func testALineDraggedToTheGraphOrItsButtonIsPlotted() {
        let screen = Screen(worksheet: worksheet)
        screen.press("1", "minus", "x")
        screen.selectLine()
        screen.expectAnswers(1)
        firstDrop(
            of: screen.line("1 minus x"), on: screen.graphButton, brings: screen.graph,
            "a line dropped on the Graph button opens the graph")
        screen.expect(screen.graph("1 curve"), "a line dropped on the Graph button is plotted")
        screen.graphButton.tap()
        screen.press("execute", "2", "minus", "x")
        screen.selectLine()
        let second = screen.line("2 minus x")
        lift(second, to: screen.key("execute"))
        XCTAssertTrue(second.exists && screen.key("badge Plot").exists, "A line dropped on a key is not as it was")
        XCTAssertFalse(screen.graph.exists, "A line dropped on a key opened the graph")
        screen.graphButton.tap()
        screen.expect(screen.graph("1 curve"), "the graph is shown again")
        screen.expectAnswers(2)
        lift(second, to: screen.graph("1 curve"))
        screen.expect(screen.graph("2 curves"), "a line dropped on the graph is plotted")
    }

    func testATabChosenWhileTheGraphHasTheKeypadsPlaceBringsTheKeypadBack() {
        let screen = Screen(worksheet: worksheet)
        screen.press("x")
        // The tab already chosen, and another.
        for (tab, key) in [("Basic", "pi"), ("Trigonometry", "sine")] {
            screen.graphButton.tap()
            screen.expect(screen.graph, "the graph is shown")
            XCTAssertFalse(screen.key("execute").exists, "The graph does not have the keypad's place")
            screen.press(tab)
            screen.expect(screen.key(key), "the keypad is back on \(tab)")
            XCTAssertFalse(screen.graph.exists, "The graph is still shown")
        }
        screen.expect(screen.line("x"), "the line is as it was")
    }

    func testADragOfASliderIsOneStepToUndo() {
        let screen = Screen(worksheet: worksheet)
        screen.press("Letters", "a", "x")
        screen.selectLine()
        screen.press("badge Plot")
        screen.expect(screen.slider("a", at: "1"), "Plot gives a the value 1 and a slider")
        let slider = screen.slider("a")
        // From −10 to 10 the value 1 is at 0.55 of the way. Slow enough for
        // many values on the way.
        slider.place(across: 0.55).drag(to: slider.place(across: 0.85), speed: 100)
        let isMoved = NSPredicate(format: "value != '1'")
        XCTAssertTrue(isMoved.evaluate(with: slider), "The drag did not move the slider")
        screen.press("Undo")
        screen.expect(screen.slider("a", at: "1"), "one undo gives back the value before the drag")
        screen.expect(screen.graph("1 curve"), "the undo leaves the curve")
        // The step before the drag is Plot, so the drag left no other.
        screen.press("Undo")
        XCTAssertTrue(slider.waitForNonExistence(timeout: Screen.patience), "The next undo did not take Plot back")
    }

    func testTheFirstLineOnScreenStaysAsTheAnswersOfTheLinesChange() throws {
        try dragTheLinesAndSlide(heldUp: nil)
    }

    /// The app is held up for a second from the finger's touch of the lines, as a
    /// busy one is. The drag is over by then, so the app is told of all of it at
    /// once, and the system's list moves the lines by none of it.
    func testLinesDraggedWhileTheAppIsHeldUpMoveAsFarAsTheFingerAndStayAsAnswersCome() throws {
        try dragTheLinesAndSlide(heldUp: 1)
    }

    /// Drags the lines down by 100 points, and then the slider to about 6.5, where
    /// it rests. That gives each line a fraction for its answer, and its own line
    /// too, so every row gets taller, those above the lines on screen too.
    private func dragTheLinesAndSlide(heldUp: Double?) throws {
        let opening = ["a:1", "b:/a"] + (1...14).map { "\($0)-b" } + ["a*x"]
        let screen = Screen(worksheet: worksheet, opening: opening, heldUp: heldUp)
        screen.expect(screen.answer("13"), "the lines are answered")
        screen.selectLine()
        screen.press("badge Plot")
        let slider = screen.slider("a")
        screen.expect(slider, "Plot gives a its slider")
        func row(_ number: Int) -> CGRect? { screen.row(of: "\(number) minus b") }
        // An app that is held up can take a finger put down on the maths to be held
        // there, which selects, so the drag starts between the maths and the answer.
        let line = try XCTUnwrap(row(11))
        let corner = screen.app.coordinate(withNormalizedOffset: .zero)
        let start = corner.withOffset(CGVector(dx: line.midX, dy: line.midY))
        // In an app held up, the system's list moved the lines by none of a drag at
        // 400 or 600 points a second, 8 times of 8, and by all but 11 points of one
        // at 200, 5 times of 7. The finger rests before it lifts, so the lines do
        // not go on far: held up, the list is told only where the finger was first
        // and last, and 2 times of 24 took one that rested for one that still moved.
        start.press(
            forDuration: 0, thenDragTo: start.withOffset(CGVector(dx: 0, dy: 100)),
            withVelocity: heldUp == nil ? 200 : 600, thenHoldForDuration: heldUp == nil ? 0 : 0.2)
        // Less the 10 points before a drag is one and the last step of the finger,
        // which the app is not told of, and more as the lines go on after it.
        let moved = try XCTUnwrap(row(11), "Line 11 is not on screen").minY - line.minY
        XCTAssertGreaterThan(moved, 100 - 15, "The lines did not move as far as the finger")
        // Both are drawn on whole pixels, a third of a point tall.
        let top = screen.app.scrollViews.firstMatch.frame.minY - 0.1
        let first = try XCTUnwrap((1...13).first { row($0).map { $0.minY >= top } == true }, "No line is on screen")
        XCTAssertLessThan(first, 10, "The drag did not scroll the lines")
        let name = "\(first) minus b"
        let rowsBefore = try XCTUnwrap(screen.rows())
        let before = try XCTUnwrap(rowsBefore.frame(of: name))
        slider.place(across: 0.55).drag(to: slider.place(across: 0.825), speed: 200)
        // Where the row is and how tall are read together.
        let end = Date.now + Screen.patience
        var rows = screen.rows()
        while rows?.frame(of: name).map({ $0.height > before.height + 20 }) != true, Date.now < end {
            rows = screen.rows()
        }
        let taller = try XCTUnwrap(rows?.frame(of: name), "Line \(first) is not on screen with its answer")
        XCTAssertGreaterThan(taller.height, before.height + 20, "The answer of line \(first) is no taller")
        guard abs(taller.minY - before.minY) > 1 else { return }
        // Lines that moved stay where they went, and a reading at a bad time does not last.
        Thread.sleep(forTimeInterval: 1)
        let later = screen.rows()
        XCTFail(
            """
            Line \(first) moved from \(before.minY) to \(taller.minY), and a second later is at \
            \(later?.frame(of: name)?.minY.description ?? "no place").
            Before: \(rowsBefore)
            As it moved: \(rows?.description ?? "nothing")
            Later: \(later?.description ?? "nothing")
            """)
    }

    func testAFingerHeldOnACurveTracesItAndADragFromItPans() throws {
        let screen = Screen(worksheet: worksheet)
        screen.press("1", "minus", "x")
        screen.selectLine()
        screen.press("badge Plot")
        let graph = screen.graph("1 curve")
        screen.expect(graph, "Plot opens the graph with the line's curve")
        // The curve is at 1 across and 0 up. A tenth of the way down, it is
        // far to the left of there.
        let (onCurve, away) = (
            graph.place(across: 0.55), graph.coordinate(withNormalizedOffset: CGVector(dx: 0.55, dy: 0.1))
        )
        away.press(forDuration: 1)
        XCTAssertEqual(screen.traced, "", "A press held away from the curve traced it")
        onCurve.press(
            forDuration: 1, thenDragTo: graph.place(across: 0.75), withVelocity: 100, thenHoldForDuration: 0.3)
        screen.expect(screen.graph("x from minus 10 to 10"), "the graph stays as the curve is traced")
        let said = screen.traced.replacing("minus ", with: "-").split(separator: ", y ")
        let across = try XCTUnwrap(Double(said[0].dropFirst(2)), "The trace says \(said)")
        XCTAssertEqual(across, 5, accuracy: 0.3, "The point did not follow the finger")
        XCTAssertEqual(try XCTUnwrap(Double(said[1])), 1 - across, accuracy: 1e-9, "The height is not the curve's")
        onCurve.drag(to: graph.place(across: 0.75), speed: 400)
        XCTAssertEqual(screen.traced, "", "A touch of the graph did not end the trace")
        XCTAssertFalse(screen.graph("x from minus 10 to 10").exists, "A drag from the curve did not pan")
    }

    func testATapOnADotShowsItsLabelAndATapElsewhereClosesIt() {
        let screen = Screen(worksheet: worksheet, opening: ["1-x"])
        screen.selectLine()
        screen.press("badge Plot")
        let dot = screen.dot("Root, x 1")
        screen.expect(dot, "the curve's root is marked")
        dot.place(across: 0.5).tap()
        let label = screen.pointLabel("Root")
        screen.expect(label, "a tap on the dot shows its label")
        XCTAssertEqual(label.value as? String, "x 1, y 0")
        XCTAssertFalse(label.frame.contains(CGPoint(x: dot.frame.midX, y: dot.frame.midY)), "The label is on its dot")
        audit(screen, "the graph and a point's label")
        screen.graph("1 curve").coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.9)).tap()
        XCTAssertTrue(label.waitForNonExistence(timeout: Screen.patience), "A tap elsewhere left the label")
    }

    /// At the largest size the sentence is taller than what the graph or the
    /// keypad leaves of the lines.
    func testTheEndOfASentenceTallerThanTheLinesIsReachedByScrolling() {
        let screen = Screen(worksheet: worksheet, opening: ["1-x", "1*1-x"], textIsLargest: true)
        // The app opens on the last line.
        screen.expectAnswers(2)
        screen.selectLine()
        screen.press("badge Plot")
        screen.expect(screen.graph("1 curve"), "the last line is plotted")
        screen.graphButton.tap()
        screen.line("1 minus x").tap()
        screen.selectLine()
        screen.press("badge Plot")
        screen.expect(screen.graph("2 curves"), "the first line is plotted")
        let sentence = screen.text(beginning: "The same as the")
        screen.expect(sentence, "the later line says its curve is the same")
        for (name, floor) in [("graph", screen.graph("2 curves")), ("keypad", screen.key("fraction"))] {
            if name == "keypad" { screen.graphButton.tap() }
            let bottom = floor.frame.minY
            func place(_ height: Double) -> XCUICoordinate {
                screen.app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 100, dy: bottom - height))
            }
            for _ in 0..<3 { place(200).drag(to: place(-150), speed: 1000) }
            XCTAssertGreaterThan(sentence.frame.maxY, bottom, "All of the sentence is on screen above the \(name)")
            for _ in 0..<3 { place(40).drag(to: place(240), speed: 1000) }
            XCTAssertLessThanOrEqual(sentence.frame.maxY, bottom, "Its end is not reached above the \(name)")
            XCTAssertGreaterThan(sentence.frame.maxY, bottom - 200, "Its end is past the top above the \(name)")
        }
    }
}
