import Testing

@testable import Keypad

/// The functions' names on keys are of few sizes, whatever the reader's text size.
struct WordSizeTests {
    /// Eight points a letter, on keys with room for 45.
    private func sizes(growth: Double, _ names: [String] = ["ln", "sin", "log", "asin", "sinh", "acosh"]) -> WordSize {
        WordSize(names: names, room: 45, growth: growth) { 8 * Double($0.count) }
    }

    /// Sin alone has room to be 1.875 times as large, and sinh 1.41.
    @Test func eachNameIsAsLargeAsOneOfAsManyLettersAndNoMoreThanAQuarterLargerThanTheNext() {
        let sizes = sizes(growth: 2.6)
        #expect(sizes.long == 1.125 && sizes.middle == 1.125 * 1.25 && sizes.short == 1.125 * 1.25 * 1.25)
        #expect(sizes.size(of: "ln", width: 16, in: 45) == sizes.short)
        #expect(sizes.size(of: "sinh", width: 32, in: 45) == sizes.middle)
        #expect(sizes.size(of: "acosh", width: 40, in: 45) == sizes.long)
    }

    @Test func eachIsNoLargerThanItsKeyHasRoomFor() {
        let sizes = WordSize(names: ["sin", "cosh", "acosh"], room: 45, growth: 2.6) {
            ["sin": 40.0, "cosh": 42][$0] ?? 44
        }
        #expect(sizes == WordSize(short: 45.0 / 40, middle: 45.0 / 42, long: 45.0 / 44))
    }

    @Test func aLongNameOnAKeyOfTwoColumnsIsAsTheShortOnes() {
        let sizes = sizes(growth: 2.6)
        #expect(sizes.size(of: "besselj", width: 56, in: 106, isOnTwoColumns: true) == sizes.short)
        #expect(sizes.size(of: "besselj", width: 64, in: 106, isOnTwoColumns: true) == sizes.long)
    }

    @Test func noNameIsLargerThanTheTextNorSmallerThanAtTheUsualSize() {
        #expect(sizes(growth: 1.1) == WordSize(short: 1.1, middle: 1.1, long: 1.1))
        #expect(sizes(growth: 1) == WordSize(short: 1, middle: 1, long: 1))
        #expect(sizes(growth: 2.6, ["gammas"]).long == 1, "A name with no room")
    }
}
