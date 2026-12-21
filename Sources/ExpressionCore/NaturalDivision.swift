/// Long division of one natural number by another, and the greatest common
/// divisor, which is how a fraction is kept in lowest terms.
extension Natural {
    /// The quotient and the remainder of the number divided by `divisor`,
    /// which is above zero: `quotient × divisor + remainder` is the number,
    /// and the remainder is below the divisor.
    ///
    /// This is Knuth's Algorithm D (The Art of Computer Programming, volume
    /// 2, section 4.3.1) in base 10⁹. Both numbers are first multiplied by
    /// one factor, so the divisor's top limb is at least half the base; each
    /// limb of the quotient is then guessed from the top two limbs of what
    /// is left and the top limb of the divisor, and the guess is corrected
    /// against the divisor's second limb, after which it is at most one too
    /// large. A guess one too large leaves what is left below zero, and the
    /// divisor is added back once.
    func quotientAndRemainder(dividingBy divisor: Natural) -> (quotient: Natural, remainder: Natural) {
        precondition(!divisor.isZero, "a division by zero reaches no natural number")
        guard divisor <= self else { return (.zero, self) }
        guard divisor.limbs.count > 1 else {
            let (quotient, remainder) = dividedBy(divisor.limbs[0])
            return (quotient, Natural(UInt64(remainder)))
        }
        let base = Self.base
        let factor = UInt32(base / (UInt64(divisor.limbs[divisor.limbs.count - 1]) + 1))
        let lower = divisor.times(factor).limbs
        let length = lower.count
        // The number times the factor, with one limb more than the number has,
        // so the top limb of every window is in it.
        var rest = times(factor).limbs
        rest += [UInt32](repeating: 0, count: limbs.count + 1 - rest.count)
        let top = UInt64(lower[length - 1])
        let second = UInt64(lower[length - 2])
        var quotient = [UInt32](repeating: 0, count: limbs.count - length + 1)
        for start in quotient.indices.reversed() {
            let leading = UInt64(rest[start + length]) * base + UInt64(rest[start + length - 1])
            var guess = leading / top
            var guessRemainder = leading % top
            while guess >= base || guess * second > guessRemainder * base + UInt64(rest[start + length - 2]) {
                guess -= 1
                guessRemainder += top
                if guessRemainder >= base { break }
            }
            if subtract(guess, times: lower, from: &rest, at: start) {
                guess -= 1
                addBack(lower, to: &rest, at: start)
            }
            quotient[start] = UInt32(guess)
        }
        let remainder = Natural(limbs: Array(rest[0..<length])).dividedBy(factor).quotient
        return (Natural(limbs: quotient), remainder)
    }

    /// The greatest common divisor of `left` and `right`, by Euclid's
    /// algorithm; it is 0 only when both are.
    static func greatestCommonDivisor(_ left: Natural, _ right: Natural) -> Natural {
        var larger = left
        var smaller = right
        while !smaller.isZero {
            (larger, smaller) = (smaller, larger.quotientAndRemainder(dividingBy: smaller).remainder)
        }
        return larger
    }

    /// Takes `guess` times `divisor` from the window of `rest` that starts at
    /// `start` and is one limb longer than the divisor, and says whether the
    /// window went below zero, when it holds its value plus base to the
    /// power of its length.
    private func subtract(_ guess: UInt64, times divisor: [UInt32], from rest: inout [UInt32], at start: Int) -> Bool {
        let base = Self.base
        var carry: UInt64 = 0
        var borrow: UInt64 = 0
        for index in divisor.indices {
            // The guess is below the base, so this is below 2⁶³.
            let product = guess * UInt64(divisor[index]) + carry
            carry = product / base
            let subtrahend = product % base + borrow
            let limb = UInt64(rest[start + index])
            borrow = limb < subtrahend ? 1 : 0
            rest[start + index] = UInt32(limb + borrow * base - subtrahend)
        }
        let subtrahend = carry + borrow
        let limb = UInt64(rest[start + divisor.count])
        let negative = limb < subtrahend
        rest[start + divisor.count] = UInt32(limb + (negative ? base : 0) - subtrahend)
        return negative
    }

    /// Adds `divisor` back to the window of `rest` that starts at `start`,
    /// after a guess one too large took the window below zero; the carry
    /// out of its top limb cancels the base the subtraction borrowed.
    private func addBack(_ divisor: [UInt32], to rest: inout [UInt32], at start: Int) {
        let base = Self.base
        var carry: UInt64 = 0
        for index in divisor.indices {
            let sum = UInt64(rest[start + index]) + UInt64(divisor[index]) + carry
            rest[start + index] = UInt32(sum % base)
            carry = sum / base
        }
        rest[start + divisor.count] = UInt32((UInt64(rest[start + divisor.count]) + carry) % base)
    }
}
