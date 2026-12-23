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

    func testALineDraggedToTheGraphOrItsButtonIsPlotted() {
        let screen = Screen(worksheet: worksheet)
        screen.press("1", "minus", "x")
        screen.selectLine()
        screen.expectAnswers(1)
        startTheSystemsPartOfADrag(of: screen.line("1 minus x"), in: screen)
        lift(screen.line("1 minus x"), to: screen.graphButton)
        screen.expect(screen.graph, "a line dropped on the Graph button opens the graph")
        screen.expect(screen.graph("1 curve"), "a line dropped on the Graph button is plotted")
        screen.graphButton.tap()
        screen.press("execute", "2", "minus", "x")
        screen.selectLine()
        screen.graphButton.tap()
        screen.expect(screen.graph("1 curve"), "the graph is shown again")
        screen.expectAnswers(2)
        lift(screen.line("2 minus x"), to: screen.graph("1 curve"))
        screen.expect(screen.graph("2 curves"), "a line dropped on the graph is plotted")
    }

    func testADragOfASliderIsOneStepToUndo() {
        let screen = Screen(worksheet: worksheet)
        screen.press("letters", "a", "x")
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

    /// Drags `line`, the only one, to a key, where a drop does nothing, and
    /// leaves it as it was, selected.
    ///
    /// iOS runs a drag in a process of its own, `druid`, which it starts at the
    /// first touch of something that can be dragged, and which stays. When the
    /// line moves, UIKit gives `druid` 2.2 s to answer and then cancels the
    /// drag, and the app is told of none. So where `druid` is slow to start,
    /// the first drag in a simulator is lost, however long the finger holds the
    /// target. No test can see whether it is ready, so this only gives it time:
    /// with it held up by 12 s as it started the next drag came through, and by
    /// 20 s it did not.
    private func startTheSystemsPartOfADrag(of line: XCUIElement, in screen: Screen) {
        lift(line, to: screen.key("execute"))
        XCTAssertTrue(line.exists && screen.key("badge Plot").exists, "A line dropped on a key is not as it was")
        XCTAssertFalse(screen.graph.exists, "A line dropped on a key opened the graph")
    }
}
