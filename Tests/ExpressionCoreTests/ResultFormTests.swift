import Testing

@testable import ExpressionCore

/// The forms an exact answer carries, in order: exact, decimal, and a mixed
/// number where there is one.
struct ResultFormTests {
    /// The text of each form of what `row`, typed in `TreeNotation`, works
    /// out to.
    static func forms(_ row: String) throws -> [String] {
        try TreeNotation.tree(row).read().exactValue().forms.map(\.text)
    }

    @Test func aThirdIsExactThenApproximateAndAQuarterIsExactThenExact() throws {
        #expect(try Self.forms("@frac(1;3)") == ["1/3", "≈ 0.3333333333"])
        #expect(try Self.forms("@frac(1;4)") == ["1/4", "0.25"])
        let third = try TreeNotation.tree("@frac(1;3)").read().exactValue().forms
        guard case .decimal(let decimal) = third[1] else {
            Issue.record("the second form of 1/3 is not its decimal form")
            return
        }
        #expect(decimal.isApproximate)
        guard case .decimal(let quarter) = try TreeNotation.tree("@frac(1;4)").read().exactValue().forms[1] else {
            Issue.record("the second form of 1/4 is not its decimal form")
            return
        }
        #expect(!quarter.isApproximate)
    }

    @Test func eachAnswerHasTheFormsTheTableSays() throws {
        let cases: [(row: String, forms: [String])] = [
            ("@frac(7;2)", ["7/2", "3.5", "3 1/2"]), ("-@frac(7;2)", ["-7/2", "-3.5", "-3 1/2"]),
            ("@frac(22;7)", ["22/7", "≈ 3.142857143", "3 1/7"]), ("@frac(-1;2)", ["-1/2", "-0.5"]),
            ("@frac(4;2)", ["2"]), ("0", ["0"]), ("-12", ["-12"]), ("1.5", ["3/2", "1.5", "1 1/2"]),
            ("9999999999", ["9999999999"]), ("@pow(10;10)", ["10000000000", "1×10^10"]),
            ("12345678901", ["12345678901", "≈ 1.23456789×10^10"]),
            ("@frac(100000000001;3)", ["100000000001/3", "≈ 3.333333333×10^10", "33333333333 2/3"]),
        ]
        for (row, forms) in cases {
            #expect(try Self.forms(row) == forms, "\(row)")
        }
    }

    /// The fraction of a mixed number is in lowest terms and between 0 and
    /// 1, and the whole number and it make the number again.
    @Test func aMixedNumberMakesTheNumberAgain() throws {
        var random = SeededGenerator(seed: 10)
        for _ in 0..<500 {
            let top = NaturalTests.draw(limbs: Int.random(in: 1...4, using: &random), using: &random)
            let bottom = NaturalTests.draw(limbs: Int.random(in: 1...3, using: &random), using: &random)
            let number = try Fraction.reduced(
                isNegative: Bool.random(using: &random), top: top, bottom: bottom.isZero ? .one : bottom)
            let mixed = number.forms.compactMap { form -> (WholeNumber, Fraction)? in
                guard case .mixed(let whole, let fraction) = form else { return nil }
                return (whole, fraction)
            }
            #expect(mixed.count == (!number.isWhole && number.top > number.bottom ? 1 : 0))
            guard let (whole, fraction) = mixed.first else { continue }
            #expect(!fraction.isNegative && fraction.top < fraction.bottom && !fraction.top.isZero)
            #expect(Natural.greatestCommonDivisor(fraction.top, fraction.bottom).isOne)
            let size = try Fraction(WholeNumber(digits: whole.digits)!).adding(fraction)
            #expect((whole.isNegative ? size.negated : size) == number)
        }
    }

    /// The decimal form is the second form whenever it is written otherwise
    /// than the exact form, and never shows more than ten significant digits.
    @Test func theDecimalFormIsLeftOutOnlyWhenItIsWrittenAsTheExactForm() throws {
        for (row, _) in ExactArithmeticTests.cases {
            guard let number = try? TreeNotation.tree(row).read().exactValue() else { continue }
            let decimal = DecimalForm(number)
            let forms = number.forms
            #expect(forms.first == .exact(number))
            #expect(forms.contains(.decimal(decimal)) == (decimal.text != ResultForm.exact(number).text), "\(row)")
            #expect(decimal.digits.count <= DecimalForm.significantDigits)
        }
    }
}
