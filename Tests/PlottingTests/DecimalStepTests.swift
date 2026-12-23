import Testing

@testable import Plotting

/// A place along an axis is given as a round number no finer than it can be
/// pointed at.
struct DecimalStepTests {
    @Test func aStepIsTheSmallestThatIsLongEnough() {
        #expect(DecimalStep(atLeast: 0.05).value == 0.05)
        #expect(DecimalStep(atLeast: 0.051).value == 0.1)
        #expect(DecimalStep(atLeast: 11).value == 20)
        #expect(DecimalStep(atLeast: 3e-280).value == 5e-280)
    }

    @Test func aNumberGoesToTheNearestMultipleWrittenExactly() {
        let step = DecimalStep(atLeast: 0.05)
        #expect(step.nearest(to: 1.234)?.text == "1.25")
        #expect(step.nearest(to: -0.31)?.text == "−0.3")
        #expect(step.nearest(to: 0.02)?.text == "0")
        #expect(DecimalStep(atLeast: 1e-10).nearest(to: 1e30) == nil)
        for number in [Double.nan, .infinity] { #expect(step.nearest(to: number) == nil) }
    }
}
