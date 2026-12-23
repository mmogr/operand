import ExpressionCore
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

    @Test func aDecimalFormIsWrittenAsALabelIsWithEveryDigit() throws {
        func text(_ units: String, isNegative: Bool = false, scale: Int = 0) throws -> String {
            let number = Structure.decimal(WholeNumber(digits: units, isNegative: isNegative)!, scale: scale)
            return DecimalText(DecimalForm(try number.exactValue())).text
        }
        #expect(try text("144", scale: 2) == "1.44")
        #expect(try text("1234567891", isNegative: true, scale: 12) == "−0.001234567891")
        #expect(try text("12345678912", scale: 3) == "1.234567891×10⁷")
        #expect(try text("0") == "0")
        #expect(try text("5" + String(repeating: "0", count: 400)) == "5×10⁴⁰⁰")
    }

    @Test func aNumberIsAnExactExpression() throws {
        #expect(
            DecimalText(units: -127, exponent: -2).structure
                == .decimal(WholeNumber(digits: "127", isNegative: true)!, scale: 2))
        #expect(DecimalText(units: 12, exponent: 3).structure == .whole(WholeNumber(digits: "12000")!))
        #expect(DecimalText(units: 0, exponent: -4).structure == .whole(WholeNumber(digits: "0")!))
    }
}
