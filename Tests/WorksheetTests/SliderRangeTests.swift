import Testing

@testable import Worksheet

/// A slider goes between two numbers in round steps, and reaches both.
struct SliderRangeTests {
    static func number(_ text: String) throws -> PlainNumber { try #require(PlainNumber(text: text)) }

    @Test func aStepIsRoundAndAtMostAHundredthOfTheRange() throws {
        for (lower, upper, step) in [
            ("-10", "10", "0.2"), ("0", "10", "0.1"), ("-5", "5", "0.1"), ("0", "1", "0.01"), ("0", "7", "0.05"),
            ("-1000", "1000", "20"), ("0", "0.000000001", "0.000000001"), ("999999999", "999999999.5", "0.005"),
            ("999999999", "999999999.000000001", "0.000001"),
        ] {
            let range = try SliderRange(from: lower, to: upper)
            #expect(PlainNumber(ticks: range.step) == (try Self.number(step)), "\(lower) to \(upper)")
        }
        #expect(SliderRange.starting == (try SliderRange(from: "-10", to: "10")))
    }

    /// Never a double's own digits, as 0.30000000000000004.
    @Test func aValueIsAMultipleOfTheStepOrAnEnd() throws {
        let range = try SliderRange(from: "-5", to: "5")
        for (value, text) in [
            (-0.3, "-0.3"), (0.1 + 0.2, "0.3"), (0.04, "0"), (-0.04, "0"), (4.99, "5"), (9, "5"), (-9, "-5"),
            (.infinity, "5"), (.nan, "-5"),
        ] {
            #expect(range.nearest(to: value).text == text, "\(value)")
        }
        for count in 0...1_000 {
            let text = range.nearest(to: -5 + Double(count) / 100).text
            #expect(text.count <= 4, "\(text)")
        }
        // An end that is no multiple of the step is reached all the same.
        let uneven = try SliderRange(from: "-0.33", to: "9.87")
        #expect(uneven.nearest(to: -0.33).text == "-0.33" && uneven.nearest(to: 9.87).text == "9.87")
        #expect(uneven.nearest(to: 0.02).text == "0" && uneven.nearest(to: 9.86).text == "9.87")
        let far = try SliderRange(from: "999999999", to: "999999999.5")
        #expect(far.nearest(to: 999_999_999.2512).text == "999999999.25")
    }

    @Test func aRangeThatIsEmptyReversedOrNotOfNumbersIsRefusedWithASentence() throws {
        for (lower, upper, refusal) in [
            ("1", "1.0", SliderRangeRefusal.empty), ("2", "1", .reversed), ("", "1", .notNumbers),
            ("0", "pi", .notNumbers), ("0", "1000000000", .notNumbers),
        ] {
            #expect(throws: refusal, "\(lower) to \(upper)") { try SliderRange(from: lower, to: upper) }
            #expect(refusal.sentence.hasSuffix("."))
        }
        #expect(Set([SliderRangeRefusal.empty, .reversed, .notNumbers].map(\.sentence)).count == 3)
    }
}
