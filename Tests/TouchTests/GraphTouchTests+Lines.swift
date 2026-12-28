import XCTest

/// What becomes of lines scrolled by hand as a row above the first one on screen
/// gets another height by something other than an answer: what a plot says under
/// its line, and a slider's own line as its range moves its value.
extension GraphTouchTests {
    /// Sums whose rows stay as tall whatever a slider does.
    private static let sums = (1...12).map { "\($0)+1" }

    private func sum(_ number: Int, in screen: Screen) -> CGRect? { screen.row(of: "\(number) plus 1") }

    /// Drags the lines until the first sum's row begins a little beneath the top of
    /// the list, so that it is the first whole row on screen and what is above it is
    /// cut off there, and gives where the row is. The finger goes down between the
    /// maths and the answers, and rests before it lifts, so the lines do not go on.
    private func putTheFirstSumAtTheTop(in screen: Screen) throws -> CGRect {
        let list = screen.app.scrollViews.firstMatch.frame
        let finger = screen.app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: list.midX, dy: list.minY + list.height * 0.6))
        func drag(by distance: Double) {
            finger.press(
                forDuration: 0, thenDragTo: finger.withOffset(CGVector(dx: 0, dy: distance)), withVelocity: 200,
                thenHoldForDuration: 0.2)
        }
        // The app opens at the end of its lines, and draws a row only near the screen.
        for _ in 0..<6 where sum(1, in: screen).map({ $0.minY > list.minY + 25 }) != true {
            drag(by: list.height * 0.35)
        }
        let far = try XCTUnwrap(sum(1, in: screen), "The first sum is not drawn").minY - list.minY
        XCTAssertGreaterThan(far, 25, "The lines were not dragged as far as the first sum")
        // The system takes the first 10 points of a finger's way to see that it drags.
        drag(by: 15 - far - 10)
        let row = try XCTUnwrap(sum(1, in: screen), "The first sum is not on screen")
        XCTAssertTrue(4...30 ~= row.minY - list.minY, "The first sum is \(row.minY - list.minY) points beneath the top")
        return row
    }

    private func expectTheFirstSum(at place: CGRect, in screen: Screen, _ when: String, line: UInt = #line) throws {
        let now = try XCTUnwrap(sum(1, in: screen), "The first sum is not on screen \(when)", line: line)
        XCTAssertEqual(now.minY, place.minY, accuracy: 1, "The first sum moved \(when)", line: line)
    }

    /// With a at 1, a·x has the curve of x, and the later of the two lines says so
    /// beneath its maths once the graph is first shown and has rested, which makes
    /// its row taller. It says so no longer once the slider has given a another
    /// value, whichever: a slow app is not told of a finger's last places before it
    /// lifts, so where the slider then rests is not the same on every machine.
    func testTheFirstLineOnScreenStaysAsWhatAPlotSaysOfALineAboveItComesAndGoes() throws {
        let screen = Screen(worksheet: worksheet, opening: ["a:1", "a*x", "x"] + Self.sums, plotting: ["a*x", "x"])
        screen.expect(screen.answer("13"), "the lines are answered")
        let place = try putTheFirstSumAtTheTop(in: screen)
        let sentence = screen.text(beginning: "The same as the")
        XCTAssertFalse(sentence.exists, "A line says of its curve what the graph was not asked")
        screen.graphButton.tap()
        screen.expect(screen.graph("2 curves"), "the graph draws both curves")
        screen.expect(sentence, "the later line says its curve is the same")
        XCTAssertLessThan(sentence.frame.minY, place.minY, "The sentence is not above the first sum")
        try expectTheFirstSum(at: place, in: screen, "as the sentence came")
        let slider = screen.slider("a")
        slider.place(across: 0.55).drag(to: slider.place(across: 0.75), speed: 200)
        XCTAssertTrue(
            sentence.waitForNonExistence(timeout: Screen.patience),
            "The sentence stayed, with the slider at \(slider.value ?? "nothing") and the first sum "
                + "\((sum(1, in: screen)?.minY ?? .nan) - place.minY) points from where it was")
        try expectTheFirstSum(at: place, in: screen, "as the sentence went")
    }

    /// A range that begins at 1.5 moves a from 1 to there, and its line shows 3/2,
    /// which is taller than 1. The range is taken as the other end is touched, with
    /// the system's keyboard still up, so the list keeps its size.
    func testTheFirstLineOnScreenStaysAsASlidersRangeMovesItsValue() throws {
        let screen = Screen(worksheet: worksheet, opening: ["a:1"] + Self.sums + ["a*x"], plotting: ["a*x"])
        screen.expect(screen.answer("13"), "the lines are answered")
        screen.graphButton.tap()
        screen.expect(screen.graph("1 curve"), "the graph draws the curve")
        let fields = screen.app.textFields
        let (least, greatest) = (fields["Least value of a"], fields["Greatest value of a"])
        // At its end, where the caret then is.
        least.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.5)).tap()
        screen.expect(screen.app.keyboards.firstMatch, "the system's keyboard comes for the range")
        let place = try putTheFirstSumAtTheTop(in: screen)
        least.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 3) + "1.5")
        greatest.tap()
        screen.expect(screen.slider("a", at: "1.5"), "the range moves the slider's value")
        screen.expect(screen.answer("3 over 2"), "the slider's line shows its answer")
        try expectTheFirstSum(at: place, in: screen, "as the range moved the slider's value")
    }
}
