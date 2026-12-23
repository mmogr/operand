import XCTest

/// What a touch does on a line, or an answer, wider than its row.
extension TouchTests {
    private static let product = String(repeating: "999 times ", count: 9)

    /// A product too long for its row, and so is what it comes to.
    private static let wide = String(repeating: "999*", count: 9) + "2"

    func testAWideLineScrollsSidewaysAndAPressHeldSelectsInIt() {
        let screen = Screen(worksheet: worksheet, opening: [Self.wide])
        let line = screen.line(Self.product + "2")
        screen.expect(line, "the app opens on a line wider than its row")
        let window = screen.app.windows.firstMatch.frame
        let row = screen.app.coordinate(withNormalizedOffset: .zero)
        let down = line.frame.midY - window.minY
        func place(_ across: Double) -> XCUICoordinate {
            row.withOffset(CGVector(dx: window.width * across, dy: down))
        }
        let left = line.frame.minX
        XCTAssertLessThan(left, 0, "The line did not scroll to keep its caret in sight")
        // Near the left edge, near the right one, between, and at the line's end.
        for spot in [place(0.15), place(0.7), place(0.4), line.place(across: 0.999)] {
            spot.tap()
            XCTAssertEqual(line.frame.minX, left, accuracy: 0.5, "A tap at \(spot.screenPoint) moved the line")
        }
        place(0.2).drag(to: place(0.6), speed: 400)
        XCTAssertGreaterThan(line.frame.minX, left + 40, "A drag sideways did not scroll the line")
        XCTAssertFalse(screen.key("line").exists, "A drag sideways on a wide line selected")
        screen.press("3")
        let typed = screen.line(Self.product + "23")
        screen.expect(typed, "the key goes in at the caret, and takes the place of nothing")
        let end = typed.frame.minX
        place(0.5).press(forDuration: 1, thenDragTo: place(0.01), withVelocity: .slow, thenHoldForDuration: 0.5)
        screen.expect(screen.key("line"), "a press held and then dragged selects in a wide line")
        XCTAssertGreaterThan(typed.frame.minX, end + 40, "The line did not follow a selection to its edge")
        screen.press("7")
        XCTAssertTrue(typed.waitForNonExistence(timeout: Screen.patience), "The key did not replace the part selected")
    }

    func testADragUpOrDownOnAWideLineOrItsAnswerScrollsTheLinesAndATapTurnsTheAnswer() {
        let screen = Screen(worksheet: worksheet, opening: (1...8).map { "\($0)\($0)" } + [Self.wide])
        // A fraction, which has a decimal to turn to.
        screen.press("divide", "7")
        let line = screen.line("start fraction, \(Self.product)2, over 7, end fraction")
        screen.expect(line, "the wide line is a fraction")
        screen.expect(screen.answer, "the wide line is worked out")
        XCTAssertGreaterThan(screen.answer.frame.minY, line.frame.midY, "The answer is not beneath the line")
        // Short of the keypad, and back from where no line is under it.
        for (name, element) in [("line", line), ("answer", screen.answer)] {
            let (start, top) = (element.place(across: 0.5), element.frame.midY)
            start.drag(to: start.withOffset(CGVector(dx: 0, dy: 60)), speed: 300)
            XCTAssertGreaterThan(
                element.frame.midY, top + 20, "A drag down on the wide \(name) did not scroll the lines")
            let above = screen.line("66").place(across: 0.5)
            above.drag(to: above.withOffset(CGVector(dx: 0, dy: -150)), speed: 1000)
        }
        screen.answer.tap()
        screen.expect(screen.answer(beginning: "approximately"), "a tap on the wide answer turns it to its decimal")
    }
}
