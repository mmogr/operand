import Testing

@testable import ExpressionCore

/// The native arithmetic's whole numbers, held to machine arithmetic where
/// it reaches, to values worked out independently with Python's integers
/// beyond it, and to the laws of arithmetic on numbers of every size.
struct NaturalTests {
    static func natural(_ digits: String) -> Natural {
        Natural(WholeNumber(digits: digits)!)
    }

    /// A number of `limbs` limbs drawn from `random`, its limbs leaning to
    /// 0, 1, the base's half and its top, where carries and borrows go wrong.
    static func draw(limbs: Int, using random: inout SeededGenerator) -> Natural {
        let edges: [UInt32] = [0, 1, 499_999_999, 500_000_000, 999_999_998, 999_999_999]
        return Natural(
            limbs: (0..<limbs).map { _ in
                Bool.random(using: &random)
                    ? edges.randomElement(using: &random)! : UInt32.random(in: 0..<1_000_000_000, using: &random)
            })
    }

    @Test func digitsAreCutIntoLimbsAndJoinedBack() {
        for digits in ["0", "7", "999999999", "1000000000", "1000000001", "123456789012345678901234567890"] {
            #expect(Self.natural(digits).digits == digits)
        }
        #expect(Self.natural("1000000000").limbs == [0, 1])
        #expect(Self.natural("0").limbs.isEmpty)
        #expect(Self.natural("000123").digits == "123")
        #expect(Natural(limbs: [5, 0, 0]).limbs == [5])
        #expect(Natural(powerOfTen: 0).digits == "1")
        #expect(Natural(powerOfTen: 9).digits == "1" + String(repeating: "0", count: 9))
        #expect(Natural(powerOfTen: 20).digits == "1" + String(repeating: "0", count: 20))
    }

    @Test func theDigitCountIsTheLengthOfTheDigits() {
        var random = SeededGenerator(seed: 11)
        for limbs in 0..<8 {
            let number = Self.draw(limbs: limbs, using: &random)
            #expect(number.digitCount == number.digits.count)
        }
        #expect(Natural.zero.digitCount == 1)
    }

    @Test func smallNumbersAgreeWithMachineArithmetic() {
        var random = SeededGenerator(seed: 1)
        for _ in 0..<2_000 {
            let left = UInt64.random(in: 0...UInt64(UInt32.max), using: &random)
            let right = UInt64.random(in: 0...UInt64(UInt32.max), using: &random)
            let (larger, smaller) = (max(left, right), min(left, right))
            #expect(Natural(left) + Natural(right) == Natural(left + right))
            #expect(Natural(larger) - Natural(smaller) == Natural(larger - smaller))
            #expect(Natural(left) * Natural(right) == Natural(left * right))
            #expect((Natural(left) < Natural(right)) == (left < right))
            #expect(Natural(left).small == Int(left))
            if right > 0 {
                let (quotient, remainder) = Natural(left).quotientAndRemainder(dividingBy: Natural(right))
                #expect(quotient == Natural(left / right) && remainder == Natural(left % right))
            }
        }
    }

    @Test func largeNumbersAreTheValuesPythonGives() {
        var power = Natural.one
        for _ in 0..<200 { power = power.times(2) }
        for _ in 0..<150 { power *= Natural(3) }
        let expected =
            "5945485725406936288498602875076590820199844118587451146656264515"
            + "63731642791068651270736904218747229713754019390778814623215595290624"
        #expect(power.digits == expected)
        #expect(Natural(UInt64.max).small == nil)
        #expect(Natural(UInt64(Int.max)).small == Int.max)
        #expect(Natural(UInt64(Int.max) + 1).small == nil)
    }

    @Test func sumsDifferencesAndProductsKeepTheLawsOfArithmetic() {
        var random = SeededGenerator(seed: 2)
        for _ in 0..<300 {
            let left = Self.draw(limbs: Int.random(in: 0...12, using: &random), using: &random)
            let right = Self.draw(limbs: Int.random(in: 0...12, using: &random), using: &random)
            let other = Self.draw(limbs: Int.random(in: 0...4, using: &random), using: &random)
            #expect(left + right - right == left)
            #expect(left + right == right + left)
            #expect(left * right == right * left)
            #expect(left * (right + other) == left * right + left * other)
            #expect(left.times(7) == left * Natural(7))
            #expect(left.times(999_999_999) == left * Natural(999_999_999))
            #expect(left <= left + right && (right.isZero || left < left + right))
        }
    }
}
