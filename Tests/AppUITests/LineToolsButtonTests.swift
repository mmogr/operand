import Testing

@testable import AppUI

/// Where the button for a line's tools is in a row, whose last lines can be all that is
/// in view.
struct LineToolsButtonTests {
    @Test func itIsHalfwayDownARowWhereThatIsInView() {
        #expect(LineToolsButton.shift(inRow: 60, within: -200...100) == 0)
        #expect(LineToolsButton.shift(inRow: 800, within: 300...600) == 0)
        // Shorter than a touch, which goes past it by as much above as beneath.
        #expect(LineToolsButton.shift(inRow: 30, within: -7...300) == 0)
    }

    /// Ten rows of the largest text on a closed phone, at their foot, their top and
    /// between.
    @Test(arguments: (0...20).map { 26.3 * Double($0) })
    func allOfItIsInViewWhereverATallRowIsScrolled(_ top: Double) {
        let (height, space) = (800.0, top...top + 274)
        let middle = height / 2 + LineToolsButton.shift(inRow: height, within: space)
        #expect(middle - 22 >= space.lowerBound && middle + 22 <= space.upperBound)
        #expect(middle - 22 >= 0 && middle + 22 <= height)
    }

    /// A row that goes off the screen takes it along, so it is never over another.
    @Test func itStaysInItsRow() {
        #expect(LineToolsButton.shift(inRow: 800, within: 790...1_064) == 800 - 22 - 400)
        #expect(LineToolsButton.shift(inRow: 800, within: -250...24) == 22 - 400)
        #expect(LineToolsButton.shift(inRow: 60, within: 55...300) == 8)
    }
}
