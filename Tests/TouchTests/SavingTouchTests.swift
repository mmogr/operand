import XCTest

/// Where a failed save is said, and what becomes of the lines as it comes and
/// goes. The worksheet's folder is the test's own, and a save fails while nothing
/// can be written in it.
@MainActor final class SavingTouchTests: TouchTestCase {
    /// Sums whose rows are all as tall, more than the lines have room for.
    private static let sums = (1...16).map { "\($0)+1" }
    /// Two lines with a curve each, after twelve of the sums and before six.
    private static let curves = ["x", "2*x"]
    private static let sumsAroundCurves = (1...12).map { "\($0)+1" } + curves + (13...18).map { "\($0)+1" }

    private func sum(_ number: Int, in screen: Screen) -> CGRect? { screen.row(of: "\(number) plus 1") }

    private func sentence(in screen: Screen) -> XCUIElement {
        screen.text(beginning: "The worksheet could not be saved.")
    }

    /// Has each save fail from here on, or succeed again, as the folder takes no
    /// file or takes one. The app is told of neither: it learns of it a second
    /// after its next change, as it saves. The folder takes files again before the
    /// test's tear-down, which deletes it.
    private func saves(succeed: Bool) throws {
        let folder = worksheet.path(percentEncoded: false)
        try FileManager.default.setAttributes([.posixPermissions: succeed ? 0o755 : 0o555], ofItemAtPath: folder)
        if !succeed {
            addTeardownBlock {
                try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder)
            }
        }
    }

    /// Waits until a save has failed and the sentence that says so is on screen,
    /// above the lines and not among them, and gives the list as it then is.
    private func expectTheSentence(in screen: Screen, line: UInt = #line) -> CGRect {
        let sentence = sentence(in: screen)
        screen.expect(sentence, "a save that failed is said on screen", line: line)
        let list = screen.app.scrollViews.firstMatch.frame
        XCTAssertTrue(sentence.isHittable, "The sentence is not on screen", line: line)
        XCTAssertLessThanOrEqual(sentence.frame.maxY, list.minY + 0.5, "The sentence is among the lines", line: line)
        return list
    }

    /// The lines are dragged down, so that the first of them are far above the
    /// screen and the last beneath it. Two of those on screen are plotted, and a
    /// tap on a curve's mark is a change that shows no line again, so the lines
    /// stay scrolled by hand. The sums above the two are as tall whatever it does.
    func testAFailedSaveIsSaidAboveLinesScrolledByHandWhichStayAsItComesAndGoes() throws {
        let screen = Screen(worksheet: worksheet, opening: Self.sumsAroundCurves, plotting: Set(Self.curves))
        screen.expect(screen.answer("19"), "the lines are answered")
        let list = screen.app.scrollViews.firstMatch.frame
        let finger = screen.app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: list.midX, dy: list.minY + list.height * 0.3))
        finger.press(
            forDuration: 0, thenDragTo: finger.withOffset(CGVector(dx: 0, dy: 210)), withVelocity: 200,
            thenHoldForDuration: 0.2)
        // Both are drawn on whole pixels, a third of a point tall.
        let first = try XCTUnwrap(
            (1...12).first { sum($0, in: screen).map { $0.minY >= list.minY - 0.1 } == true }, "No line is on screen")
        XCTAssertTrue(7...10 ~= first, "The drag left line \(first) the first on screen")
        let before = try (first...12).map { try XCTUnwrap(sum($0, in: screen), "Line \($0) is not drawn").minY }
        let marks = screen.app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'curve '"))
        XCTAssertEqual(marks.count, 2, "The two curves' marks are not both on screen")

        try saves(succeed: false)
        marks.firstMatch.tap()
        let shorter = expectTheSentence(in: screen)
        XCTAssertGreaterThan(shorter.minY, list.minY + 20, "The lines have no less room")
        /// How far each sum from the first on screen to the twelfth is from where it
        /// was, and that the first whole one beneath `top` is among them.
        func expectTheLinesInPlace(beneath top: Double, _ when: String, line: UInt = #line) throws {
            let now = try (first...12).map {
                try XCTUnwrap(sum($0, in: screen), "Line \($0) is not drawn \(when)", line: line).minY
            }
            XCTAssertTrue(now.contains { $0 >= top - 0.1 }, "None of the lines is on screen \(when)", line: line)
            for (number, places) in zip(first...12, zip(before, now)) {
                XCTAssertEqual(
                    places.1, places.0, accuracy: 1, "Line \(number) moved \(places.1 - places.0) points \(when)",
                    line: line)
            }
        }
        try expectTheLinesInPlace(beneath: shorter.minY, "as the sentence came")

        try saves(succeed: true)
        marks.firstMatch.tap()
        XCTAssertTrue(sentence(in: screen).waitForNonExistence(timeout: Screen.patience), "The sentence stayed")
        let again = screen.app.scrollViews.firstMatch.frame
        XCTAssertEqual(again.minY, list.minY, accuracy: 0.5, "The lines do not have their room again")
        try expectTheLinesInPlace(beneath: again.minY, "as the sentence went")
    }

    /// The lines are where the app put them, at their end, with the last one
    /// edited. Then the first one on screen is edited, which the sentence would
    /// come over.
    func testAFailedSaveIsSaidAboveLinesAtTheirEndWhichStayThereAndTheEditedLineStaysInView() throws {
        let screen = Screen(worksheet: worksheet, opening: Self.sums)
        screen.expect(screen.answer("17"), "the lines are answered")
        let list = screen.app.scrollViews.firstMatch.frame
        let last = try XCTUnwrap(sum(16, in: screen), "The last line is not on screen")
        func expectTheLastLine(_ value: String, _ when: String, line: UInt = #line) throws {
            screen.expect(screen.line(value), "the last line reads \(value)", line: line)
            let now = try XCTUnwrap(screen.row(of: value), "The last line is not on screen \(when)", line: line)
            XCTAssertEqual(
                now.minY, last.minY, accuracy: 1, "The last line moved \(now.minY - last.minY) points \(when)",
                line: line)
        }

        try saves(succeed: false)
        screen.press("1")
        let shorter = expectTheSentence(in: screen)
        XCTAssertGreaterThan(shorter.minY, list.minY + 20, "The lines have no less room")
        try expectTheLastLine("16 plus 11", "as the sentence came")
        try saves(succeed: true)
        screen.press("1")
        XCTAssertTrue(sentence(in: screen).waitForNonExistence(timeout: Screen.patience), "The sentence stayed")
        try expectTheLastLine("16 plus 111", "as the sentence went")

        let first = try XCTUnwrap(
            (1...15).first { sum($0, in: screen).map { $0.minY >= list.minY - 0.1 } == true }, "No line is on screen")
        let top = try XCTUnwrap(sum(first, in: screen))
        XCTAssertLessThan(top.minY, shorter.minY, "The sentence would not come over line \(first)")
        screen.line("\(first) plus 1").place(across: 0.97).tap()
        try saves(succeed: false)
        screen.press("1")
        let under = expectTheSentence(in: screen)
        let edited = screen.line("\(first) plus 11")
        let shown = NSPredicate { _, _ in
            MainActor.assumeIsolated { edited.exists && under.insetBy(dx: 0, dy: -1).contains(edited.frame) }
        }
        // It looks before it waits, as the wait looks once a second.
        let isShown =
            shown.evaluate(with: nil)
            || XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: shown, object: nil)], timeout: 5) == .completed
        XCTAssertTrue(isShown, "The sentence left the edited line partly or wholly hidden")
    }
}
