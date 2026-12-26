import Testing

@testable import Keypad

/// The functions' names on keys are of few sizes, whatever the reader's text size.
struct WordSizeTests {
    /// Ten points a letter, on keys with room for 45.
    private func sizes(growth: Double) -> WordSize {
        WordSize(names: ["ln", "sin", "log", "asin", "sinh", "gamma"], room: 45, growth: growth) {
            10 * Double($0.count)
        }
    }

    @Test func eachShortNameIsAsLargeAsTheWidestOfThemHasRoomFor() {
        let sizes = sizes(growth: 2.6)
        #expect(sizes == WordSize(short: 1.5, long: 1.125))
        #expect(sizes.size(ofWidth: 20, in: 45) == 1.5 && sizes.size(ofWidth: 30, in: 45) == 1.5)
    }

    @Test func theLongerNamesAreAllOfOneSizeAndALongOneOnAWideKeyIsAsTheShortOnes() {
        let sizes = sizes(growth: 2.6)
        #expect(sizes.size(ofWidth: 40, in: 45) == 1.125 && sizes.size(ofWidth: 50, in: 45) == 1.125)
        #expect(sizes.size(ofWidth: 70, in: 106) == 1.5)
    }

    @Test func noNameIsLargerThanTheTextNorSmallerThanAtTheUsualSize() {
        #expect(sizes(growth: 1.1) == WordSize(short: 1.1, long: 1.1))
        #expect(sizes(growth: 1) == WordSize(short: 1, long: 1))
    }
}
