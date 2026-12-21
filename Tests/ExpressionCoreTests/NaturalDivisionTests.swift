import Testing

@testable import ExpressionCore

/// Long division and the greatest common divisor, held to their definitions
/// on numbers of every size and to values worked out with Python's integers.
struct NaturalDivisionTests {
    @Test func theQuotientTimesTheDivisorPlusTheRemainderIsTheNumber() {
        var random = SeededGenerator(seed: 3)
        for _ in 0..<1_000 {
            let number = NaturalTests.draw(limbs: Int.random(in: 0...14, using: &random), using: &random)
            var divisor = NaturalTests.draw(limbs: Int.random(in: 1...8, using: &random), using: &random)
            if divisor.isZero { divisor = .one }
            let (quotient, remainder) = number.quotientAndRemainder(dividingBy: divisor)
            #expect(quotient * divisor + remainder == number)
            #expect(remainder < divisor)
        }
    }

    @Test func aProductDividedByOneFactorIsTheOtherExactly() {
        var random = SeededGenerator(seed: 4)
        for _ in 0..<300 {
            let left = NaturalTests.draw(limbs: Int.random(in: 1...10, using: &random), using: &random)
            let right = NaturalTests.draw(limbs: Int.random(in: 1...10, using: &random), using: &random)
            guard !right.isZero else { continue }
            #expect(left * right == (left * right).quotientAndRemainder(dividingBy: right).quotient * right)
            #expect((left * right).quotientAndRemainder(dividingBy: right) == (left, .zero))
        }
    }

    @Test func divisionGivesTheValuesPythonGives() {
        let number = NaturalTests.natural(
            "258086210989349276047917817413172383631691140276099547911280598425927853437317437263620645695945684346")
        let divisor = NaturalTests.natural("5474401089420219382077155933569751764")
        let (quotient, remainder) = number.quotientAndRemainder(dividingBy: divisor)
        #expect(quotient.digits == "47144191076558945424614072994417867433227685520994655087626615996")
        #expect(remainder.digits == "4812461632204010708069702390874067402")
    }

    /// A guess one too large for a limb of the quotient, which the check
    /// against the divisor's second limb does not catch when that limb is 0,
    /// so the divisor is added back: 1.5 × 10²⁷ over 5 × 10²⁶ + 999,999,999.
    @Test func aGuessOneTooLargeIsAddedBack() {
        let number = NaturalTests.natural("1500000000000000000000000000")
        let divisor = NaturalTests.natural("500000000000000000999999999")
        #expect(divisor.limbs == [999_999_999, 0, 500_000_000])
        let (quotient, remainder) = number.quotientAndRemainder(dividingBy: divisor)
        #expect(quotient == Natural(2))
        #expect(remainder.digits == "499999999999999998000000002")
    }

    @Test func aNumberBelowTheDivisorIsTheRemainder() {
        let number = NaturalTests.natural("123456789012345678901")
        let divisor = NaturalTests.natural("123456789012345678902")
        #expect(number.quotientAndRemainder(dividingBy: divisor) == (.zero, number))
        #expect(number.quotientAndRemainder(dividingBy: number) == (.one, .zero))
        #expect(Natural.zero.quotientAndRemainder(dividingBy: divisor) == (.zero, .zero))
    }

    @Test func theGreatestCommonDivisorDividesBothAndLeavesNoCommonFactor() {
        var random = SeededGenerator(seed: 5)
        for _ in 0..<200 {
            let common = NaturalTests.draw(limbs: Int.random(in: 1...3, using: &random), using: &random)
            let left = NaturalTests.draw(limbs: Int.random(in: 1...6, using: &random), using: &random) * common
            let right = NaturalTests.draw(limbs: Int.random(in: 1...6, using: &random), using: &random) * common
            let divisor = Natural.greatestCommonDivisor(left, right)
            guard !divisor.isZero else {
                #expect(left.isZero && right.isZero)
                continue
            }
            let leftPart = left.quotientAndRemainder(dividingBy: divisor)
            let rightPart = right.quotientAndRemainder(dividingBy: divisor)
            #expect(leftPart.remainder.isZero && rightPart.remainder.isZero)
            #expect(Natural.greatestCommonDivisor(leftPart.quotient, rightPart.quotient).isOne)
            #expect(common.isZero || divisor.quotientAndRemainder(dividingBy: common).remainder.isZero)
        }
    }

    @Test func theGreatestCommonDivisorIsTheValuePythonGives() {
        var left = Natural(7)
        for _ in 0..<100 { left = left.times(2) }
        for _ in 0..<50 { left = left.times(3) }
        let right = NaturalTests.natural("3596615680000000000000000000000000000000000000000")
        #expect(Natural.greatestCommonDivisor(left, right) == Natural(8_070_450_532_247_928_832))
        #expect(Natural.greatestCommonDivisor(.zero, right) == right)
        #expect(Natural.greatestCommonDivisor(right, .zero) == right)
        #expect(Natural.greatestCommonDivisor(.zero, .zero).isZero)
    }
}
