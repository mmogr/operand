import Testing

@testable import ExpressionCore

/// The decimal form of an exact number: its digits, how they are rounded,
/// when it is approximate, and how it is written. The expected text agrees
/// with the same rule written again in Python over `fractions.Fraction`.
struct DecimalFormTests {
    /// The decimal form of what `row`, typed in `TreeNotation`, works out to.
    static func form(_ row: String) throws -> DecimalForm {
        DecimalForm(try TreeNotation.tree(row).read().exactValue())
    }

    static let cases: [(row: String, text: String)] = [
        ("1/3", "≈ 0.3333333333"), ("2/3", "≈ 0.6666666667"), ("1/4", "0.25"), ("-1/3", "≈ -0.3333333333"),
        ("1/7", "≈ 0.1428571429"), ("1/8", "0.125"), ("22/7", "≈ 3.142857143"), ("-7/2", "-3.5"), ("0", "0"),
        ("-0", "0"), ("9999999999", "9999999999"), ("99999999999", "≈ 1×10^11"), ("12345678901", "≈ 1.23456789×10^10"),
        ("@pow(10;20)", "1×10^20"), ("0.99999999995", "≈ 1"), ("1.0000000005", "≈ 1.000000001"),
        ("-1.0000000005", "≈ -1.000000001"), ("1.00000000005", "≈ 1"), ("0.00012345", "0.00012345"),
        ("0.000012345", "1.2345×10^-5"), ("0.0001", "0.0001"), ("0.00005", "5×10^-5"),
        ("@frac(1;@pow(2;20))", "≈ 9.536743164×10^-7"), ("@frac(1;@pow(2;40))", "≈ 9.094947018×10^-13"),
        ("123456789.012", "≈ 123456789"), ("@frac(1;@pow(3;2000))", "≈ 5.721245195×10^-955"),
        ("@frac(@pow(10;9999);3)", "≈ 3.333333333×10^9998"),
    ]

    @Test func eachNumberIsWrittenAsTheTableSays() throws {
        for (row, text) in Self.cases {
            #expect(try Self.form(row).text == text, "\(row)")
        }
    }

    /// The engine sends a value that is not rational at 30 significant
    /// digits, as an exact decimal, and it is rounded once, here: these are
    /// what bridge/tests/test_failures.py holds the engine to sending.
    @Test func aValueTheEngineSendsAtThirtyDigitsIsShownRoundedToTen() throws {
        // Each value's 30 digits, its scale, and what is shown.
        let cases: [(String, (Int, String))] = [
            ("223606797749978969640917366873", (29, "≈ 2.236067977")),  // √5
            ("670820393249936908922752100619", (29, "≈ 6.708203932")),  // √45
            ("820651806648289808550087352603", (30, "≈ 0.8206518066")),  // √33/7
            ("444265125649031645485029395110", (29, "≈ 4.442651256")),  // ln 85
            ("451085950651685004115884018501", (29, "≈ 4.510859507")),  // ln 91
            ("314159265358979323846264338328", (29, "≈ 3.141592654")),  // π
        ]
        for (digits, (scale, text)) in cases {
            let value = Structure.decimal(try #require(WholeNumber(digits: digits)), scale: scale)
            #expect(DecimalForm(try value.exactValue()).text == text, "\(digits)")
        }
        // A tie is rounded away from zero: the eleventh digit is 5, and none
        // follows it.
        #expect(try Self.form("731030485650").text == "≈ 7.310304857×10^11")
        #expect(try Self.form("-731030485650").text == "≈ -7.310304857×10^11")
    }

    @Test func oneHundredFactorialIsShownToTenSignificantDigits() throws {
        let form = try Self.form((1...100).map(String.init).joined(separator: "*"))
        #expect(form.text == "≈ 9.332621544×10^157")
        #expect(form.digits.count == DecimalForm.significantDigits && form.exponent == 157)
    }

    /// Every form shows at most `significantDigits` digits, within half a
    /// unit of its last place of the number, a tie away from zero, and is
    /// marked approximate exactly when what it shows is not the number.
    @Test func everyFormIsTheNumberRoundedToTheNearestAndMarkedWhenItIsNot() throws {
        var random = SeededGenerator(seed: 8)
        for _ in 0..<1_000 {
            let top = NaturalTests.draw(limbs: Int.random(in: 1...3, using: &random), using: &random)
            let bottom = NaturalTests.draw(limbs: Int.random(in: 1...3, using: &random), using: &random)
            let number = try Fraction.reduced(
                isNegative: Bool.random(using: &random), top: top, bottom: bottom.isZero ? .one : bottom)
            let form = DecimalForm(number)
            #expect(form.digits.count <= DecimalForm.significantDigits)
            #expect(form.digits == "0" || (form.digits.first != "0" && form.digits.last != "0"))
            let shown = try Self.value(of: form)
            #expect(form.isApproximate == (shown != number))
            let unit = try Self.power(form.exponent - DecimalForm.significantDigits + 1)
            let error = try shown.adding(number.negated)
            let twiceError = try error.adding(error)
            #expect(twiceError.top * unit.bottom <= unit.top * twiceError.bottom)
            if twiceError.top * unit.bottom == unit.top * twiceError.bottom, !error.top.isZero {
                #expect(shown.top * number.bottom > number.top * shown.bottom)
            }
        }
    }

    /// Ten to the power `exponent`, as an exact number.
    static func power(_ exponent: Int) throws -> Fraction {
        try Fraction(WholeNumber(digits: "10")!).raised(to: Fraction(WholeNumber(digits: String(abs(exponent)))!))
            .raised(to: exponent < 0 ? Fraction(WholeNumber(digits: "1", isNegative: true)!) : .one)
    }

    /// The number a form shows.
    static func value(of form: DecimalForm) throws -> Fraction {
        let digits = try Fraction(WholeNumber(digits: form.digits, isNegative: form.isNegative)!)
        return try digits.multiplied(by: power(form.exponent - form.digits.count + 1))
    }
}
