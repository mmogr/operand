import Testing

@testable import ExpressionCore

/// The exact numbers of the native arithmetic: lowest terms, the sign on
/// the numerator, decimals as the fractions they write, powers, and the
/// bound on their size.
struct FractionTests {
    static func whole(_ text: String) throws -> Fraction {
        try Fraction(WholeNumber(digits: text.trimmingPrefix("-").description, isNegative: text.hasPrefix("-"))!)
    }

    static func fraction(_ top: String, _ bottom: String) throws -> Fraction {
        try whole(top).divided(by: whole(bottom))
    }

    /// The number `text` writes as `a` or `a/b`.
    static func number(_ text: String) throws -> Fraction {
        let parts = text.split(separator: "/").map(String.init)
        return parts.count == 1 ? try whole(parts[0]) : try fraction(parts[0], parts[1])
    }

    /// The number as `numerator/denominator`, or the numerator alone when it
    /// is whole.
    static func text(_ number: Fraction) -> String {
        number.isWhole ? number.numerator.text : number.numerator.text + "/" + number.denominator.text
    }

    @Test func aFractionIsInLowestTermsWithItsSignOnTheNumerator() throws {
        let cases: [(written: String, expected: String)] = [
            ("6/4", "3/2"), ("-6/4", "-3/2"), ("6/-4", "-3/2"), ("-6/-4", "3/2"), ("0/-5", "0"), ("-0/7", "0"),
            ("12/4", "3"), ("12/-12", "-1"), ("1000000000000000000000/-3000000000000000000000", "-1/3"),
        ]
        for (written, expected) in cases {
            let number = try Self.number(written)
            #expect(Self.text(number) == expected, "\(written)")
            #expect(!number.denominator.isNegative)
        }
        #expect(try Self.fraction("0", "-5") == Self.whole("0"))
        #expect(try !Self.fraction("0", "-5").numerator.isNegative)
        #expect(try Self.fraction("2", "4") == Self.fraction("-3", "-6"))
    }

    /// Sums, products, quotients and powers of fractions small enough for
    /// machine arithmetic agree with it, reduced by Euclid's algorithm here.
    @Test func smallFractionsAgreeWithMachineArithmetic() throws {
        func reduced(_ top: Int, _ bottom: Int) -> String {
            var (larger, smaller) = (abs(top), abs(bottom))
            while smaller != 0 { (larger, smaller) = (smaller, larger % smaller) }
            let sign = (top < 0) != (bottom < 0) && top != 0 ? "-" : ""
            let (upper, lower) = (abs(top) / larger, abs(bottom) / larger)
            return lower == 1 ? sign + String(upper) : sign + String(upper) + "/" + String(lower)
        }
        var random = SeededGenerator(seed: 6)
        for _ in 0..<2_000 {
            let upperLeft = Int.random(in: -999...999, using: &random)
            let lowerLeft = Int.random(in: 1...999, using: &random)
            let upperRight = Int.random(in: -999...999, using: &random)
            let lowerRight = Int.random(in: 1...999, using: &random)
            let left = try Self.fraction(String(upperLeft), String(lowerLeft))
            let right = try Self.fraction(String(upperRight), String(lowerRight))
            #expect(Self.text(left) == reduced(upperLeft, lowerLeft))
            #expect(
                Self.text(try left.adding(right))
                    == reduced(upperLeft * lowerRight + upperRight * lowerLeft, lowerLeft * lowerRight))
            #expect(
                Self.text(try left.multiplied(by: right)) == reduced(upperLeft * upperRight, lowerLeft * lowerRight))
            if upperRight != 0 {
                #expect(
                    Self.text(try left.divided(by: right)) == reduced(upperLeft * lowerRight, lowerLeft * upperRight))
            } else {
                #expect(throws: ArithmeticRefusal.divisionByZero) { try left.divided(by: right) }
            }
            let count = Int.random(in: 0...4, using: &random)
            let upperPower = (0..<count).reduce(1) { partial, _ in partial * upperLeft }
            let lowerPower = (0..<count).reduce(1) { partial, _ in partial * lowerLeft }
            #expect(Self.text(try left.raised(to: Self.whole(String(count)))) == reduced(upperPower, lowerPower))
            if upperLeft != 0 {
                #expect(Self.text(try left.raised(to: Self.whole(String(-count)))) == reduced(lowerPower, upperPower))
            }
        }
    }

    /// Fractions of up to 108 digits keep the laws of arithmetic.
    @Test func largeFractionsKeepTheLawsOfArithmetic() throws {
        var random = SeededGenerator(seed: 7)
        func draw() throws -> Fraction {
            let top = NaturalTests.draw(limbs: Int.random(in: 1...12, using: &random), using: &random)
            let bottom = NaturalTests.draw(limbs: Int.random(in: 1...12, using: &random), using: &random)
            return try Fraction.reduced(
                isNegative: Bool.random(using: &random), top: top, bottom: bottom.isZero ? .one : bottom)
        }
        for _ in 0..<100 {
            let (first, second, third) = (try draw(), try draw(), try draw())
            #expect(try first.adding(second).adding(second.negated) == first)
            #expect(try first.adding(second) == second.adding(first))
            #expect(
                try first.multiplied(by: second.adding(third))
                    == first.multiplied(by: second).adding(first.multiplied(by: third)))
            if !second.top.isZero {
                #expect(try first.multiplied(by: second).divided(by: second) == first)
                #expect(
                    try second.raised(to: Self.whole("-2")) == Fraction.one.divided(by: second.multiplied(by: second)))
            }
            #expect(Natural.greatestCommonDivisor(first.top, first.bottom).isOne || first.top.isZero)
        }
    }

    @Test func aDecimalIsTheFractionItWritesExactly() throws {
        // The unscaled digits and the scale, as `["decimal",150,2]` writes 1.50.
        let cases: [(decimal: String, expected: String)] = [
            ("150 2", "3/2"), ("5 1", "1/2"), ("-15 1", "-3/2"), ("5 0", "5"), ("0 3", "0"), ("125 3", "1/8"),
            ("1 20", "1/100000000000000000000"), ("3 -2", "300"), ("-1000 3", "-1"),
        ]
        for (decimal, expected) in cases {
            let parts = decimal.split(separator: " ").map(String.init)
            let unscaled = WholeNumber(
                digits: parts[0].trimmingPrefix("-").description, isNegative: parts[0].hasPrefix("-"))!
            #expect(Self.text(try Fraction(unscaled, scale: Int(parts[1])!)) == expected, "\(decimal)")
        }
    }

    @Test func zerosWrittenAfterADecimalsDigitsDoNotMakeItTooLarge() throws {
        let written = WholeNumber(digits: "15" + String(repeating: "0", count: 20_000))!
        #expect(Self.text(try Fraction(written, scale: 20_001)) == "3/2")
        let tiny = WholeNumber(digits: "1")!
        #expect(throws: ArithmeticRefusal.tooLarge) { try Fraction(tiny, scale: Fraction.maximumDigits) }
        #expect(Self.text(try Fraction(tiny, scale: Fraction.maximumDigits - 1)).count == 2 + Fraction.maximumDigits)
        #expect(throws: ArithmeticRefusal.tooLarge) { try Fraction(tiny, scale: Int.max) }
        #expect(throws: ArithmeticRefusal.tooLarge) { try Fraction(tiny, scale: Int.min + 1) }
        #expect(try Fraction(WholeNumber(digits: "0")!, scale: Int.min + 1) == Self.whole("0"))
    }

    @Test func aNumberOverTheBoundIsTooLargeAndOneAtItIsNot() throws {
        let most = String(repeating: "9", count: Fraction.maximumDigits)
        #expect(try Self.whole(most).numerator.digits == most)
        #expect(throws: ArithmeticRefusal.tooLarge) { try Self.whole(most + "9") }
        #expect(throws: ArithmeticRefusal.tooLarge) { try Self.whole(most).adding(Self.whole("1")) }
        #expect(try Self.text(Self.fraction("1", most)) == "1/" + most)
        #expect(throws: ArithmeticRefusal.tooLarge) { try Self.fraction("1", most).divided(by: Self.whole("10")) }
    }

    @Test func aWholePowerIsWorkedOutAndAnyOtherNeedsTheEngine() throws {
        let cases: [(power: String, expected: String)] = [
            ("2 ^ 10", "1024"), ("-2 ^ 3", "-8"), ("-2 ^ 4", "16"), ("2/3 ^ -2", "9/4"), ("-7/3 ^ -3", "-27/343"),
            ("-1/2 ^ -1", "-2"), ("5 ^ 0", "1"), ("-5/7 ^ 0", "1"), ("0 ^ 0", "1"), ("0 ^ 5", "0"), ("2 ^ 4/2", "4"),
        ]
        for (power, expected) in cases {
            let parts = power.split(separator: " ^ ").map(String.init)
            #expect(Self.text(try Self.number(parts[0]).raised(to: Self.number(parts[1]))) == expected, "\(power)")
        }
        #expect(throws: ArithmeticRefusal.needsEngine) { try Self.whole("4").raised(to: Self.fraction("1", "2")) }
        #expect(throws: ArithmeticRefusal.needsEngine) { try Self.whole("0").raised(to: Self.fraction("-1", "2")) }
        #expect(throws: ArithmeticRefusal.divisionByZero) { try Self.whole("0").raised(to: Self.whole("-1")) }
    }

    /// A power of 0, 1 or −1 is small whatever its exponent, and any other
    /// power past the greatest exponent is refused before it is worked out.
    @Test func aPowerIsBoundedByItsSizeNotItsExponent() throws {
        let huge = try Self.whole("1" + String(repeating: "0", count: 100))
        let odd = try huge.adding(.one)
        #expect(try Self.whole("1").raised(to: huge) == .one)
        #expect(try Self.whole("-1").raised(to: huge) == .one)
        #expect(try Self.whole("-1").raised(to: odd) == Self.whole("-1"))
        #expect(try Self.whole("-1").raised(to: odd.negated) == Self.whole("-1"))
        #expect(try Self.whole("0").raised(to: huge) == .zero)
        #expect(throws: ArithmeticRefusal.divisionByZero) { try Self.whole("0").raised(to: huge.negated) }
        #expect(throws: ArithmeticRefusal.tooLarge) { try Self.whole("2").raised(to: huge) }
        #expect(throws: ArithmeticRefusal.tooLarge) { try Self.fraction("1", "2").raised(to: huge) }
        #expect(throws: ArithmeticRefusal.tooLarge) { try Self.fraction("1", "2").raised(to: huge.negated) }
        let greatest = try Self.whole(String(Fraction.maximumExponent + 1))
        #expect(throws: ArithmeticRefusal.tooLarge) { try Self.whole("2").raised(to: greatest) }
    }

    /// 2³³²¹⁹ has 10,000 digits and 2³³²²⁰ has 10,001, as Python counts them.
    @Test func aPowerAtTheBoundIsWorkedOutAndOneBeyondIsNot() throws {
        let power = try Self.whole("2").raised(to: Self.whole("33219"))
        #expect(power.numerator.digits.count == Fraction.maximumDigits)
        #expect(throws: ArithmeticRefusal.tooLarge) { try Self.whole("2").raised(to: Self.whole("33220")) }
        let reciprocal = try Self.fraction("-1", "2").raised(to: Self.whole("33219"))
        #expect(reciprocal.denominator.digits.count == Fraction.maximumDigits && reciprocal.numerator.text == "-1")
        #expect(throws: ArithmeticRefusal.tooLarge) { try Self.fraction("1", "2").raised(to: Self.whole("33220")) }
    }

    @Test func aNumberIsWrittenAsAWholeNumberOrAQuotient() throws {
        #expect(try Self.whole("-12").structure == .whole(WholeNumber(digits: "12", isNegative: true)!))
        #expect(
            try Self.fraction("1", "-2").structure
                == .operation(
                    .div, [.whole(WholeNumber(digits: "1", isNegative: true)!), .whole(WholeNumber(digits: "2")!)]))
    }
}
