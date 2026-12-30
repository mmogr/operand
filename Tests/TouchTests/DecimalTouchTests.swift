import XCTest

/// A number that is as simple as it can be shows its decimal with no tap, from the
/// engine itself.
@MainActor final class DecimalTouchTests: TouchTestCase {
    func testTheRootOfTwoShowsItsDecimalAndANameDefinedAsItIsExact() {
        let screen = Screen(worksheet: worksheet, opening: ["a:"])
        screen.press("square root", "2")
        screen.expect(screen.answer("approximately 1.414213562"), "the root of 2 shows its decimal")
        screen.press("execute", "Letters", "a", "Basic", "power", "2")
        screen.expect(screen.answer("2"), "the square of what it defines is 2")
        screen.press("execute", "More functions", "natural log", "2")
        screen.expect(screen.answer("approximately 0.6931471806"), "ln 2 shows its decimal")
    }
}
