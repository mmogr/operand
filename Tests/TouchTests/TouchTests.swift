import XCTest

/// What a touch does in the app itself, on a simulator. No test of the
/// package sees it: which gesture has a touch, and which row is drawn again,
/// are settled by SwiftUI and UIKit in the running app.
@MainActor final class TouchTests: XCTestCase {
    /// The folder the app keeps the test's worksheet in, new for each test.
    private var worksheet = URL.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)

    override func setUp() async throws { continueAfterFailure = false }

    /// A test that failed keeps what was on screen in the result bundle.
    override func tearDown() async throws {
        if let testRun, testRun.totalFailureCount > 0 {
            let screen = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            screen.name = "failed \(name)"
            screen.lifetime = .keepAlways
            add(screen)
        }
        XCUIApplication().terminate()
        try? FileManager.default.removeItem(at: worksheet)
    }

    func testALineReadsAsItIsTypedAndSoDoesOneInANewSection() {
        let screen = Screen(worksheet: worksheet)
        screen.press("2", "minus", "x")
        screen.expect(screen.line("2 minus x"), "the first line reads 2 minus x")
        screen.press("execute")
        // The key is on one of the few pages of templates.
        for _ in 0..<5 where !screen.key("section divider").exists { screen.press("more templates") }
        screen.expect(screen.key("section divider"), "a page of templates has the section divider")
        screen.press("section divider", "x", "plus", "1")
        screen.expect(screen.line("x plus 1"), "the line after the divider reads x plus 1")
    }

    func testADragDownFromTheMathsScrollsTheLines() {
        let screen = Screen(worksheet: worksheet)
        for digit in 1...9 { screen.press("\(digit)", "minus", "x", "execute") }
        let line = screen.line("7 minus x")
        /// Drags down from the middle of the line, and back beside it.
        func drag(_ step: String, speed: Double) {
            let (start, top) = (line.place(across: 0.5), line.frame.midY)
            start.drag(to: start.withOffset(CGVector(dx: 0, dy: 90)), speed: speed)
            XCTAssertGreaterThan(line.frame.midY, top + 40, "A drag down from \(step) did not scroll the lines")
            let beside = start.withOffset(CGVector(dx: 150, dy: 0))
            beside.drag(to: beside.withOffset(CGVector(dx: 0, dy: -200)), speed: 1000)
        }
        drag("a line that is not edited", speed: 400)
        line.tap()
        drag("the edited line", speed: 400)
        screen.press("Select")
        screen.expect(screen.key("line"), "part of the line is selected")
        for speed in [100.0, 400, 1000] { drag("a line partly selected at \(speed) points a second", speed: speed) }
        screen.press("line")
        screen.expect(screen.key("badge Plot"), "the whole of the line is selected")
        for speed in [100.0, 400, 1000] { drag("a line wholly selected at \(speed) points a second", speed: speed) }
        screen.expect(screen.key("badge Plot"), "the whole of the line is still selected")
    }

    /// The lines have less room while the app asks what goes in place of a
    /// name, as they have when the phone is opened.
    func testTheEditedLineIsShownWhenAKeyIsPressedAndWhenTheLinesHaveLessRoom() {
        let screen = Screen(worksheet: worksheet)
        for number in 11...24 { screen.press("\(number / 10)", "\(number % 10)", "execute") }
        let line = screen.line("21")
        let lines = screen.app.scrollViews.firstMatch
        line.place(across: 0.97).tap()
        // Down until the lines' edge is across it.
        let start = line.place(across: 0.5)
        let edge = lines.frame.maxY - line.frame.midY
        start.press(
            forDuration: 0, thenDragTo: start.withOffset(CGVector(dx: 0, dy: edge + 10)), withVelocity: 100,
            thenHoldForDuration: 0.3)
        XCTAssertFalse(lines.frame.contains(line.frame), "The line is not partly hidden to begin with")
        func expectShown(_ line: XCUIElement, _ what: String) {
            let shown = NSPredicate { _, _ in line.exists && lines.frame.insetBy(dx: 0, dy: -1).contains(line.frame) }
            let came = XCTWaiter.wait(for: [expectation(for: shown, evaluatedWith: nil)], timeout: 5)
            XCTAssertEqual(came, .completed, "\(what) left the edited line partly or wholly hidden")
        }
        screen.press("plus", "x")
        expectShown(screen.line("21 plus x"), "A key")
        screen.selectLine()
        screen.press("badge Substitute for x")
        screen.expect(screen.key("Cancel"), "the app asks what goes in place of x")
        expectShown(screen.line("21 plus x"), "A row under the lines")
        screen.press("Cancel", "fraction")
        expectShown(screen.line(holding: "21 plus x"), "A key that made the line taller")
    }

    /// The system's keyboard, which types a title, takes room from the lines.
    func testATitleIsShownWhileItIsTypedFarFromTheEditedLine() {
        let screen = Screen(worksheet: worksheet)
        for number in 11...24 { screen.press("\(number / 10)", "\(number % 10)", "execute") }
        for _ in 0..<5 where !screen.key("section divider").exists { screen.press("more templates") }
        screen.press("section divider", "9")
        let lines = screen.app.scrollViews.firstMatch
        let title = screen.app.textFields["Section title"].firstMatch
        for _ in 0..<10 where !screen.line("11").isHittable {
            let top = lines.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.3))
            top.press(
                forDuration: 0, thenDragTo: top.withOffset(CGVector(dx: 0, dy: 120)), withVelocity: 400,
                thenHoldForDuration: 0.2)
        }
        // Its words, as a tap on the rule beside them folds the section.
        title.place(across: 0.1).tap()
        title.typeText("Rents")
        XCTAssertEqual(title.value as? String, "Rents")
        XCTAssertTrue(title.isHittable, "The title is out of view while it is typed")
    }

    func testADragAcrossALineSelectsIt() {
        let screen = Screen(worksheet: worksheet)
        // Whichever way it goes, the key pressed next takes the place of all
        // of the line, from the symbol the finger went down on.
        for (digit, start, end) in [("1", 0.02, 0.98), ("2", 0.98, 0.02)] {
            screen.press(digit, "minus", "x")
            let line = screen.line("\(digit) minus x")
            line.place(across: start).drag(to: line.place(across: end), speed: 100)
            screen.expect(screen.key("badge Plot"), "a drag from \(start) to \(end) of the line selects all of it")
            screen.press("7", digit)
            screen.expect(screen.line("7\(digit)"), "a key takes the place of the line selected")
            screen.press("execute")
        }
    }

    func testATapOnAnAnswerTurnsItToItsNextFormAndThenTheFirst() {
        let screen = Screen(worksheet: worksheet)
        screen.press("1", "divide", "3")
        let (exact, decimal) = (screen.answer("1 over 3"), screen.answer("approximately 0.3333333333"))
        screen.expect(exact, "the answer is a third")
        exact.tap()
        screen.expect(decimal, "a tap turns it to its decimal")
        decimal.tap()
        screen.expect(exact, "a tap on the last form turns it to the first")
    }

    func testTapsPlaceTheCaretAndSelectAndRedoIsInUndosMenu() {
        let screen = Screen(worksheet: worksheet)
        screen.press("2", "plus", "x")
        screen.line("2 plus x").place(across: 0.01).tap()
        screen.press("7")
        let line = screen.line("72 plus x")
        screen.expect(line, "a tap at the start of the line puts the caret there")
        line.place(across: 0.95).doubleTap()
        screen.expect(screen.selected("path name"), "a double tap selects the name there")
        line.place(across: 0.95).tap()
        screen.expect(screen.selected("path line"), "a tap inside the selection widens it to the line")
        screen.press("5")
        screen.expect(screen.line("5"), "a key takes the place of the selection")
        screen.press("Undo")
        screen.expect(line, "Undo gives the line back")
        screen.key("Undo").press(forDuration: 1)
        screen.expect(screen.key("Redo"), "a press held on Undo shows Redo")
        screen.press("Redo")
        screen.expect(screen.line("5"), "Redo makes the change again")
    }

    func testTheSystemKeyboardGoesWhenALineOrAKeyIsTouched() {
        let screen = Screen(worksheet: worksheet)
        screen.press("1", "execute")
        for _ in 0..<5 where !screen.key("section divider").exists { screen.press("more templates") }
        screen.press("section divider", "3")
        let title = screen.app.textFields["Section title"].firstMatch
        let keyboard = screen.app.keyboards.firstMatch
        // Away from the rule beside the title, a tap on which folds.
        title.place(across: 0.2).tap()
        screen.expect(keyboard, "a tap on a title brings up the system's keyboard")
        title.typeText("Two")
        screen.line("3").tap()
        XCTAssertTrue(keyboard.waitForNonExistence(timeout: Screen.patience), "A tap on a line left the keyboard up")
        XCTAssertEqual(title.value as? String, "Two", "The title is not as it was typed")
        title.place(across: 0.02).withOffset(CGVector(dx: 30, dy: 0)).tap()
        screen.expect(keyboard, "a second tap on the title brings the keyboard back")
        screen.press("4")
        XCTAssertTrue(keyboard.waitForNonExistence(timeout: Screen.patience), "A key left the keyboard up")
    }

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

    /// Holds `line` until it lifts, and drops it on `target`. The gesture is
    /// timed before it starts, so nothing in it can be waited for. The app
    /// lifts a line about 0.6 s after the touch, and the drop is lost when the
    /// finger lifts before the app has answered that the line is over
    /// `target`. Both come late when the app's main thread is held up. With it
    /// held for 400 or 600 ms at a time, 4 drops of 5 came through with these
    /// times, and none of 8 with 1 s and 0.5 s, though `druid` was running.
    private func lift(_ line: XCUIElement, to target: XCUIElement) {
        line.press(forDuration: 3, thenDragTo: target, withVelocity: .default, thenHoldForDuration: 3)
    }
}
