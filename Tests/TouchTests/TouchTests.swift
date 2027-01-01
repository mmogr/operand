import XCTest

/// What a touch does with the lines, their answers and the keys.
@MainActor final class TouchTests: TouchTestCase {
    func testALineReadsAsItIsTypedAndSoDoesOneInANewSection() {
        let screen = Screen(worksheet: worksheet)
        screen.press("2", "minus", "x")
        screen.expect(screen.line("2 minus x"), "the first line reads 2 minus x")
        screen.press("execute")
        screen.press("More functions")
        screen.expect(screen.key("section divider"), "the tab More has the section divider")
        screen.press("section divider", "x", "plus", "1")
        screen.expect(screen.line("x plus 1"), "the line after the divider reads x plus 1")
    }

    func testEachTabShowsItsKeysAndKeepsTheLine() {
        let screen = Screen(worksheet: worksheet)
        for (tab, key, line) in [
            ("Letters", "theta", "θ"), ("Trigonometry", "sine", "sine"),
            ("More functions", "log", "log"), ("Calculus", "infinity", "infinity"),
            ("Basic", "pi", "pi"),
        ] {
            screen.press(tab)
            screen.expect(screen.selected(tab), "\(tab) is the tab chosen")
            screen.press(key)
            screen.expect(screen.line(holding: line), "the line has \(key)")
        }
    }

    /// A press on `=` types it, and one held on it offers the signs of an
    /// inequality: `≤` straight above it, and `<` two keys to the left of that.
    func testAPressHeldOnEqualsOffersTheSignsOfAnInequality() {
        let screen = Screen(worksheet: worksheet)
        let key = screen.key("equals")
        for (across, upward, said) in [
            (0.0, 1.1, "is less than or equal to"), (-2.2, 1.1, "is less than"), (0, 0, "equals"),
        ] {
            screen.press("x")
            let start = key.place(across: 0.5)
            let end = start.withOffset(CGVector(dx: across * key.frame.width, dy: -upward * key.frame.height))
            start.press(forDuration: 1, thenDragTo: end, withVelocity: 200, thenHoldForDuration: 0.2)
            screen.press("1")
            screen.expect(screen.line("x \(said) 1"), "a press held on = types what the finger lifts from")
            screen.press("execute")
        }
        screen.press("2", "equals", "1")
        screen.expect(screen.line("2 equals 1"), "a quick press types =")
    }

    /// Pressed one after another, the key for a power of e types one each time, and
    /// one held on it e alone, straight above it. `ln` is beside it.
    func testAPressHeldOnAPowerOfEOffersEAndQuickOnesTypeThePower() {
        let screen = Screen(worksheet: worksheet)
        let key = screen.key("e to a power")
        for _ in 0..<3 { key.tap() }
        let three = "the constant e to the power the constant e to the power the constant e to the power empty"
        screen.expect(screen.line("\(three), end power, end power"), "each quick press types a power of e")
        screen.press("execute")
        let start = key.place(across: 0.5)
        start.press(
            forDuration: 1, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -1.1 * key.frame.height)),
            withVelocity: 200, thenHoldForDuration: 0.2)
        screen.press("plus", "natural log", "2")
        screen.expect(
            screen.line("the constant e plus natural log of 2"), "a press held on it offers e, and ln is beside it")
        screen.press("execute")
        key.press(forDuration: 1)
        screen.press("1")
        screen.expect(screen.line("the constant e to the power 1"), "a slow press that does not leave the key is one")
    }

    func testADragDownFromTheMathsScrollsTheLines() {
        let screen = Screen(worksheet: worksheet, opening: (1...9).map { "\($0)-x" } + ["0"])
        // Rows that wait are taller and put the line 24 points from the top of the
        // screen, and the lines are not told of a drag down from there.
        screen.expectAnswers(10)
        let line = screen.line("6 minus x")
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
        line.tap()
        screen.expect(screen.key("line"), "a tap where the caret is selects part of the line")
        for speed in [100.0, 400, 1000] { drag("a line partly selected at \(speed) points a second", speed: speed) }
        screen.press("line")
        screen.expect(screen.key("badge Plot"), "the whole of the line is selected")
        for speed in [100.0, 400, 1000] { drag("a line wholly selected at \(speed) points a second", speed: speed) }
        screen.expect(screen.key("badge Plot"), "the whole of the line is still selected")
    }

    /// The lines have less room while the app asks what goes in place of a
    /// name, as they have when the phone is opened.
    func testTheEditedLineIsShownWhenAKeyIsPressedAndWhenTheLinesHaveLessRoom() {
        let screen = Screen(worksheet: worksheet, opening: (11...25).map(String.init))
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
        let margin = line.frame.minX
        func expectShown(_ line: XCUIElement, _ what: String) {
            let shown = NSPredicate { _, _ in line.exists && lines.frame.insetBy(dx: 0, dy: -1).contains(line.frame) }
            // It looks before it waits, as the wait looks once a second.
            let isShown =
                shown.evaluate(with: nil)
                || XCTWaiter.wait(for: [expectation(for: shown, evaluatedWith: nil)], timeout: 5) == .completed
            XCTAssertTrue(isShown, "\(what) left the edited line partly or wholly hidden")
            XCTAssertEqual(line.frame.minX, margin, accuracy: 0.5, "\(what) moved the lines sideways")
        }
        for key in ["plus", "x"] {
            screen.press(key)
            expectShown(screen.line(holding: "21 plus"), "The key \(key)")
        }
        screen.selectLine()
        screen.press("badge Substitute for x")
        screen.expect(screen.key("Cancel"), "the app asks what goes in place of x")
        expectShown(screen.line("21 plus x"), "A row under the lines")
        screen.press("Cancel", "fraction")
        expectShown(screen.line(holding: "21 plus x"), "A key that made the line taller")
        // The line after is past the edge, and so is the row its answer has.
        screen.press("execute")
        expectShown(screen.line("22"), "EXE")
        for key in ["power", "9", "9"] {
            screen.press(key)
            expectShown(screen.line(holding: "22"), "The key \(key)")
        }
        expectShown(screen.answer(beginning: "7,940,455"), "An answer that came beneath its line")
    }

    /// The system's keyboard, which types a title, takes room from the lines, and
    /// the keypad, which does not, gives them its own until the title is typed.
    func testATitleIsShownWhileItIsTypedFarFromTheEditedLine() {
        let screen = Screen(worksheet: worksheet, opening: (11...24).map(String.init), ["9"])
        let lines = screen.app.scrollViews.firstMatch
        let title = screen.app.textFields["Section title"].firstMatch
        for _ in 0..<10 where !screen.line("11").isHittable {
            let top = lines.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.2))
            top.drag(to: top.withOffset(CGVector(dx: 0, dy: 160)), speed: 1000)
        }
        let untouched = title.frame.midY
        // Its words, as a tap on the rule beside them folds the section.
        title.place(across: 0.1).tap()
        title.typeText("Rents")
        XCTAssertEqual(title.value as? String, "Rents")
        screen.expectTouch(on: title, "The title is out of view while it is typed")
        XCTAssertEqual(
            title.frame.midY, untouched, accuracy: 1, "The title is not where it was before the tap and the keyboard")
        let seven = screen.key("7")
        XCTAssertTrue(seven.waitForNonExistence(timeout: Screen.patience), "The keypad is drawn while a title is typed")
        screen.endTyping()
        screen.expect(seven, "the keypad comes back once the title is typed")
        XCTAssertEqual(title.frame.midY, untouched, accuracy: 1, "The lines moved as the keypad came back")
        screen.press("7")
        screen.expect(screen.line("97"), "a key types in the edited line")
        screen.expectTouch(on: screen.line("97"), "A key did not show the edited line")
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
        // Above the digits, which are 18 points high.
        XCTAssertGreaterThan(decimal.frame.height, 30, "The answer takes a touch on its digits alone")
        decimal.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.04)).tap()
        screen.expect(exact, "a tap over the last form, in its row, turns it to the first")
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

    /// A tap is not held back until no second one can follow it. The places are
    /// found before the taps, as finding a key takes about as long as that.
    func testATapActsAtOnceAndASecondSelects() {
        let screen = Screen(worksheet: worksheet)
        screen.press("2", "plus", "x")
        let corner = screen.app.coordinate(withNormalizedOffset: .zero)
        func place(_ element: XCUIElement, across fraction: Double) -> XCUICoordinate {
            let frame = element.frame
            return corner.withOffset(CGVector(dx: frame.minX + frame.width * fraction, dy: frame.midY))
        }
        let (line, seven) = (screen.line("2 plus x"), place(screen.key("7"), across: 0.5))
        let (start, end) = (place(line, across: 0.01), place(line, across: 0.95))
        end.tap()
        XCTAssertTrue(screen.selected("path name").exists, "A tap at the caret had not selected as the finger lifted")
        // Under the maths, at the foot of its row.
        start.withOffset(CGVector(dx: 0, dy: line.frame.height * 0.45)).tap()
        seven.tap()
        let typed = screen.line("72 plus x")
        screen.expect(typed, "a key pressed at once after a tap goes in where the tap was")
        let name = place(typed, across: 0.95)
        name.doubleTap()
        screen.expect(screen.selected("path name"), "a double tap selects the name there")
        // The first of these two widens the selection to the line, which can be
        // lifted, and the second is still told.
        name.doubleTap()
        screen.expect(screen.selected("path name"), "a double tap in the selection selects the name there")
    }

    /// The lines are more than there is room for over the keypad and fewer than
    /// fill the screen, so they would go to the top of a list that had both.
    func testTheSystemKeyboardGoesWhenALineIsTouchedOrTheTitleIsDone() {
        let screen = Screen(worksheet: worksheet, opening: ["1", "2", "4", "5"], ["3"])
        let titles = screen.app.textFields.matching(NSPredicate(format: "label == 'Section title'"))
        let title = titles.matching(NSPredicate(format: "value == 'Two'")).firstMatch
        let keyboard = screen.app.keyboards.firstMatch
        screen.expect(titles.firstMatch, "a title is shown")
        let untitled = titles.element(boundBy: titles.count - 1)
        let untouched = untitled.frame.midY
        // Away from the rule beside the title, a tap on which folds.
        untitled.place(across: 0.1).tap()
        screen.expect(keyboard, "a tap on a title brings up the system's keyboard")
        screen.app.typeText("Two")
        XCTAssertEqual(title.frame.midY, untouched, accuracy: 1, "Lines moved as the keypad went")
        // At its start and not at the caret, where a tap selects: the tools for a
        // selection are over the title.
        screen.line("3").place(across: 0.02).tap()
        XCTAssertTrue(keyboard.waitForNonExistence(timeout: Screen.patience), "A tap on a line left the keyboard up")
        XCTAssertEqual(title.frame.midY, untouched, accuracy: 1, "Lines moved as a line was touched")
        title.place(across: 0.02).withOffset(CGVector(dx: 30, dy: 0)).tap()
        screen.expect(keyboard, "a second tap on the title brings the keyboard back")
        screen.endTyping()
        XCTAssertTrue(keyboard.waitForNonExistence(timeout: Screen.patience), "Return left the keyboard up")
        XCTAssertEqual(title.frame.midY, untouched, accuracy: 1, "Lines moved as the keypad came back")
    }

    func testATapOnANameInVariablesShowsTheLineThatDefinesIt() {
        let screen = Screen(worksheet: worksheet, opening: ["x:4"], (1...10).map(String.init))
        let lines = screen.app.scrollViews.firstMatch
        let line = screen.line(holding: "x")
        XCTAssertFalse(line.exists && lines.frame.contains(line.frame), "The line is in view to begin with")
        screen.press("Variables")
        let name = screen.key("variable x")
        screen.expect(name, "the panel lists x")
        screen.expect(screen.text("Untitled section"), "a section of two has a heading, which the audit looks at")
        // To its full height, which `known` says why.
        let half = name.frame.midY
        // By its bar and up to the top, as a flick on an app that is slow can leave it at half.
        screen.app.navigationBars["Variables"].firstMatch.place(across: 0.5)
            .drag(to: screen.app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.05)), speed: 500)
        XCTAssertLessThan(name.frame.midY, half - 100, "The panel is not at its full height")
        audit(screen, "Variables")
        // Between its name and its value.
        name.tap()
        XCTAssertTrue(name.waitForNonExistence(timeout: Screen.patience), "The panel is open")
        XCTAssertTrue(line.waitForExistence(timeout: 5) && lines.frame.contains(line.frame), "The line is not shown")
    }
}
