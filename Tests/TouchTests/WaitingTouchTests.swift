import XCTest

/// What a touch does with the mark of a line that waits.
@MainActor final class WaitingTouchTests: TouchTestCase {
    /// The difference takes the engine some 7 s, and longer on a slow machine. It is
    /// the one line, as another's mark would go when its answer comes. The mark is
    /// beside the button at the end of the edited line, and neither is under the other.
    private func cancelALongSum(textIsLargest: Bool) {
        let screen = Screen(
            worksheet: worksheet, opening: ["1.000001^100000-1.000001^50000-x"], textIsLargest: textIsLargest)
        let mark = screen.key("Being worked out.")
        screen.expect(mark, "the line shows that it is being worked out")
        let (touch, button) = (mark.frame, screen.key(Screen.tools).frame)
        // A sum of thirds of a point can be a little less than 44.
        XCTAssertGreaterThan(min(touch.width, touch.height), 43.9)
        XCTAssertLessThanOrEqual(touch.maxX, button.minX + 0.1, "The mark is under the button")
        let (list, line) = (screen.app.scrollViews.firstMatch.frame, screen.line(holding: "to the power").frame)
        XCTAssertGreaterThanOrEqual(line.minY, list.minY, "The edited line is out of view")
        XCTAssertLessThanOrEqual(line.maxY, list.maxY, "The edited line is out of view")
        mark.tap()
        screen.expect(screen.text("Cancelled before it was worked out."), "a tap on the mark cancels it")
        XCTAssertFalse(mark.exists, "The mark is there once the line is cancelled")
    }

    func testATapOnTheMarkOfALineCancelsIt() { cancelALongSum(textIsLargest: false) }

    func testATapOnTheMarkCancelsAtTheLargestTextSize() { cancelALongSum(textIsLargest: true) }
}
