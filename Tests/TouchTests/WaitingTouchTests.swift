import XCTest

/// What a touch does with the mark of a line that waits.
@MainActor final class WaitingTouchTests: TouchTestCase {
    /// How long the engine may take to load, in seconds, which is no part of how
    /// long the sum is waited for. On a slow machine it has taken more than 20.
    private static let load = 120.0

    /// The difference takes the engine some 7 s, and longer on a slow machine. It is
    /// the one line, as another's mark would go when its answer comes. Until the
    /// engine has loaded the same mark says that, so the line is waited for from
    /// then. The mark is beside the button at the end of the edited line, and
    /// neither is under the other.
    private func cancelALongSum(textIsLargest: Bool) {
        let screen = Screen(
            worksheet: worksheet, opening: ["1.000001^100000-1.000001^50000-x"], textIsLargest: textIsLargest)
        let (loading, mark) = (screen.key("Getting ready to work this out."), screen.key("Being worked out."))
        let either = NSPredicate(format: "label IN %@", ["Getting ready to work this out.", "Being worked out."])
        screen.expect(screen.app.buttons.matching(either).firstMatch, "the line shows that it waits")
        XCTAssertTrue(!loading.exists || loading.waitForNonExistence(timeout: Self.load), "The engine did not load")
        screen.expect(mark, "the line shows that it is being worked out")
        let (touch, button) = (mark.frame, screen.key(Screen.tools).frame)
        // A sum of thirds of a point can be a little less than 44.
        XCTAssertGreaterThan(min(touch.width, touch.height), 43.9)
        XCTAssertLessThanOrEqual(touch.maxX, button.minX + 0.1, "The mark is under the button")
        let (list, line) = (screen.app.scrollViews.firstMatch.frame, screen.line(holding: "to the power").frame)
        XCTAssertGreaterThanOrEqual(line.minY, list.minY, "The edited line is out of view")
        XCTAssertLessThanOrEqual(line.maxY, list.maxY, "The edited line is out of view")
        mark.tap()
        let cancelled = screen.text("This was cancelled. Change it to work it out again.")
        screen.expect(cancelled, "a tap on the mark cancels it")
        XCTAssertFalse(mark.exists, "The mark is there once the line is cancelled")
    }

    func testATapOnTheMarkOfALineCancelsIt() { cancelALongSum(textIsLargest: false) }

    func testATapOnTheMarkCancelsAtTheLargestTextSize() { cancelALongSum(textIsLargest: true) }
}
