import Testing

@testable import Plotting

/// A label is written exactly, and read aloud as it is written.
struct DecimalTextTests {
    @Test func aNumberIsWrittenExactlyAndPastSevenPlacesAsAPowerOfTen() {
        #expect(DecimalText(units: 3, exponent: -1).text == "0.3")
        #expect(DecimalText(units: -1_250, exponent: -3).text == "−1.25")
        #expect(DecimalText(units: 5, exponent: -4).text == "0.0005")
        #expect(DecimalText(units: 5, exponent: -5).text == "5×10⁻⁵")
        #expect(DecimalText(units: 1_000_000, exponent: 0).text == "1000000")
        #expect(DecimalText(units: -15, exponent: 6).text == "−1.5×10⁷")
        #expect(DecimalText(units: -15, exponent: 6).spoken == "minus 1.5 times 10 to the power 7")
        #expect(DecimalText(units: 0, exponent: 9).text == "0")
    }
}
