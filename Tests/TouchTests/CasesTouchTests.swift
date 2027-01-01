import XCTest

/// An answer in cases, on a worksheet saved with it: a x = a√2, solved for x, which is
/// √2 where a is not 0, and any number where it is.
@MainActor final class CasesTouchTests: TouchTestCase {
    private static let usual = "Where a is not equal to 0. x equals the square root of 2."
    private static let other = "Where a equals 0. Every number is a solution."
    private static let button = "Other cases"

    /// The worksheet, with a line above the equation and a line below its answer.
    private static let saved = #"""
        {"version":10,"next":6,"sections":[{"id":1,"title":"","lines":[\#
        {"id":2,"tree":{"version":1,"root":[{"id":1,"kind":"digit","digit":3}]}},\#
        {"id":3,"tree":{"version":1,"root":[\#(equation)]}},\#
        {"id":4,"tree":{"version":1,"root":[\#(equation)]},\#
        "origin":{"operation":"solve","arguments":["x"],"source":3},\#
        "answer":{"asked":["eq",["mul","a","x"],["mul","a",["sqrt",2]]],"cases":[\#
        {"where":[["ne","a",0]],"checked":"symbolically","forms":[\#
        {"expression":["eq","x",["sqrt",2]],"approximate":false}]},\#
        {"where":[["eq","a",0]],"failed":"every-number"}]}},\#
        {"id":5,"tree":{"version":1,"root":[{"id":1,"kind":"digit","digit":7}]}}]}]}
        """#
    private static let equation = #"""
        {"id":1,"kind":"name","name":"a"},{"id":2,"kind":"name","name":"x"},{"id":3,"kind":"equals"},\#
        {"id":4,"kind":"name","name":"a"},{"id":5,"kind":"root","radicand":[{"id":6,"kind":"digit","digit":2}]}
        """#

    private func opened(textIsLargest: Bool) throws -> Screen {
        try FileManager.default.createDirectory(at: worksheet, withIntermediateDirectories: true)
        try Data(Self.saved.utf8).write(to: worksheet.appending(path: "Worksheet.json"))
        let screen = Screen(worksheet: worksheet, textIsLargest: textIsLargest)
        screen.expect(screen.answer(Self.usual), "the answer saved is shown, and nothing is asked again")
        return screen
    }

    func testOtherCasesOpenBeneathTheUsualOneAndCloseAgain() throws {
        let screen = try opened(textIsLargest: false)
        let (button, usual) = (screen.key(Self.button), screen.answer(Self.usual))
        let equation = screen.line("a x equals a the square root of 2")
        XCTAssertFalse(screen.answer(Self.other).exists, "A case is shown that is behind the button")
        XCTAssertGreaterThanOrEqual(button.frame.height, 43.5)
        XCTAssertGreaterThanOrEqual(button.frame.width, 43.5)
        XCTAssertEqual(button.value as? String, "Hidden")
        let edited = screen.app.otherElements.matching(NSPredicate(format: "selected == true"))
            .containing(NSPredicate(format: "label == 'Expression' AND value == '7'")).firstMatch
        XCTAssertTrue(edited.exists, "The last line is not the edited one")
        let (line, answer) = (equation.frame, usual.frame)
        button.tap()
        let other = screen.answer(Self.other)
        screen.expect(other, "the button opens the other case")
        XCTAssertEqual(button.value as? String, "Shown")
        // It is beneath the usual one, and that and its line are where they were beside each other.
        XCTAssertGreaterThan(other.frame.minY, button.frame.maxY - 1)
        XCTAssertEqual(usual.frame.minY - equation.frame.minY, answer.minY - line.minY, accuracy: 0.5)
        XCTAssertTrue(edited.exists, "The button took the edited line's place")
        button.tap()
        let closed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: other)
        XCTAssertEqual(XCTWaiter.wait(for: [closed], timeout: Screen.patience), .completed, "It does not close")
        XCTAssertTrue(edited.exists)
    }

    /// A tap turns the answer to its decimals, which the engine is asked for, and back; and
    /// at the largest size of text the button is in the row and opens the case too.
    func testATapTurnsTheAnswerAndNotTheButton() throws {
        let screen = try opened(textIsLargest: true)
        // The top of so large an answer is out of view, and its foot is over the button.
        func turn(_ answer: XCUIElement) {
            answer.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 1)).withOffset(CGVector(dx: 0, dy: -12)).tap()
        }
        turn(screen.answer(Self.usual))
        let decimal = screen.answer("Where a is not equal to 0. x approximately 1 point 4 1 4 2 1 3 5 6 2.")
        screen.expect(decimal, "a tap turns it to its decimals")
        let button = screen.key(Self.button)
        XCTAssertLessThanOrEqual(button.frame.maxX, screen.app.frame.maxX)
        button.tap()
        screen.expect(screen.answer(Self.other), "the button opens the other case")
        XCTAssertTrue(decimal.exists, "The button turned the answer")
        // The first case is out of view by now, and a tap on any of them turns them all.
        turn(screen.answer(Self.other))
        screen.expect(screen.answer(Self.usual), "a tap turns it back")
        XCTAssertTrue(screen.answer(Self.other).exists, "The other case closed as the answer turned")
    }
}
