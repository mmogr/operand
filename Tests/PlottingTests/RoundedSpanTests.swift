import Testing

@testable import Plotting

struct RoundedSpanTests {
    @Test(arguments: [
        (-9.92, 9.92, "−9.9", "9.9"), (0.0391, 9.92, "0.1", "9.9"), (0, 4, "0", "4"),
        (1.003, 1.0049, "1.003", "1.0049"),
        (-1234.5, 8765.4, "−1200", "8700"), (-3e-9, 2.99e-9, "−3×10⁻⁹", "2.9×10⁻⁹"), (0.3, 0.7, "0.3", "0.7"),
    ])
    func eachEndIsRoundedInwardToFewDigits(lower: Double, upper: Double, first: String, last: String) throws {
        let rounded = try #require(RoundedSpan(inside: lower..<upper))
        #expect([rounded.lower.text, rounded.upper.text] == [first, last])
    }

    /// What it gives is never past the span, by a rounding either.
    @Test func neitherEndIsEverOutsideTheSpan() throws {
        for tenths in -400...400 {
            for width in [0.1, 0.3, 1.7, 20, 333] {
                let span = Double(tenths) / 10..<Double(tenths) / 10 + width
                let rounded = try #require(RoundedSpan(inside: span))
                #expect(span.lowerBound <= rounded.lower.value && rounded.lower.value < rounded.upper.value)
                #expect(rounded.upper.value <= span.upperBound)
                #expect(rounded.upper.value - rounded.lower.value > 0.95 * width)
            }
        }
        for none in [1..<1, 0..<Double.infinity] { #expect(RoundedSpan(inside: none) == nil) }
        #expect(RoundedSpan(inside: 1e300..<1.1e300)?.lower.text == "1×10³⁰⁰")
    }
}
