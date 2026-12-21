/// A whole number of any size, zero or above, for the native arithmetic:
/// its limbs in base 10⁹, least significant first, with no zero limb at the
/// top, so zero has no limbs. The base is a power of ten so that reading a
/// `WholeNumber`'s digits and writing them back is cutting the digits into
/// runs of nine, and a power of ten is a limb shift and a small multiple.
///
/// It is written here, not taken from a package: `ExpressionCore` may import
/// only Foundation (`scripts/check_boundaries.sh`), and the arithmetic it
/// needs is the schoolbook kind, which `ExactArithmeticTests` and
/// `NaturalTests` hold against its own laws and against known values. Its
/// size is bounded by the caller (`Fraction.maximumDigits`), not here.
struct Natural: Hashable, Sendable {
    /// The base of a limb.
    static let base: UInt64 = 1_000_000_000
    /// The decimal digits a limb holds.
    static let limbDigits = 9

    /// The limbs, least significant first; never one of zero at the end.
    private(set) var limbs: [UInt32]

    static let zero = Natural(limbs: [])
    static let one = Natural(limbs: [1])

    /// The number with these limbs, any zero limbs at the top taken off.
    init(limbs: [UInt32]) {
        var limbs = limbs
        while limbs.last == 0 { limbs.removeLast() }
        self.limbs = limbs
    }

    /// The number `small`.
    init(_ small: UInt64) {
        var limbs: [UInt32] = []
        var rest = small
        while rest > 0 {
            limbs.append(UInt32(rest % Self.base))
            rest /= Self.base
        }
        self.limbs = limbs
    }

    /// The size of `number`, its sign left aside.
    init(_ number: WholeNumber) {
        let digits = Array(number.digits.utf8)
        var limbs: [UInt32] = []
        var end = digits.count
        while end > 0 {
            let start = max(0, end - Self.limbDigits)
            limbs.append(digits[start..<end].reduce(0) { $0 * 10 + UInt32($1 - UInt8(ascii: "0")) })
            end = start
        }
        self.init(limbs: limbs)
    }

    /// Ten to the power `exponent`.
    init(powerOfTen exponent: Int) {
        var power: UInt32 = 1
        for _ in 0..<exponent % Self.limbDigits { power *= 10 }
        self.init(limbs: Array(repeating: 0, count: exponent / Self.limbDigits) + [power])
    }

    var isZero: Bool { limbs.isEmpty }
    var isOne: Bool { limbs == [1] }
    var isEven: Bool { (limbs.first ?? 0).isMultiple(of: 2) }

    /// The decimal digits, with no leading zero unless the number is 0.
    var digits: String {
        guard let top = limbs.last else { return "0" }
        var text = String(top)
        for limb in limbs.dropLast().reversed() {
            let run = String(limb)
            text += String(repeating: "0", count: Self.limbDigits - run.count) + run
        }
        return text
    }

    /// How many decimal digits the number has; 1 for zero.
    var digitCount: Int {
        guard let top = limbs.last else { return 1 }
        var count = (limbs.count - 1) * Self.limbDigits + 1
        var rest = top / 10
        while rest > 0 {
            count += 1
            rest /= 10
        }
        return count
    }

    /// The number as a machine integer, or `nil` when it is above `Int.max`.
    var small: Int? {
        guard limbs.count <= 3 else { return nil }
        var value: UInt64 = 0
        for limb in limbs.reversed() {
            let (high, low) = value.multipliedFullWidth(by: Self.base)
            let (sum, overflow) = low.addingReportingOverflow(UInt64(limb))
            guard high == 0, !overflow else { return nil }
            value = sum
        }
        return value <= UInt64(Int.max) ? Int(value) : nil
    }

    static func + (left: Natural, right: Natural) -> Natural {
        var limbs: [UInt32] = []
        limbs.reserveCapacity(max(left.limbs.count, right.limbs.count) + 1)
        var carry: UInt64 = 0
        for index in 0..<max(left.limbs.count, right.limbs.count) {
            let sum = UInt64(left.limb(index)) + UInt64(right.limb(index)) + carry
            limbs.append(UInt32(sum % base))
            carry = sum / base
        }
        if carry > 0 { limbs.append(UInt32(carry)) }
        return Natural(limbs: limbs)
    }

    /// `left` less `right`, which is no greater than `left`.
    static func - (left: Natural, right: Natural) -> Natural {
        precondition(right <= left, "a natural number is never below zero")
        var limbs = left.limbs
        var borrow: UInt32 = 0
        for index in 0..<limbs.count {
            let subtrahend = UInt64(right.limb(index)) + UInt64(borrow)
            if UInt64(limbs[index]) >= subtrahend {
                limbs[index] = UInt32(UInt64(limbs[index]) - subtrahend)
                borrow = 0
            } else {
                limbs[index] = UInt32(UInt64(limbs[index]) + base - subtrahend)
                borrow = 1
            }
        }
        return Natural(limbs: limbs)
    }

    static func * (left: Natural, right: Natural) -> Natural {
        guard !left.isZero, !right.isZero else { return .zero }
        var limbs = [UInt32](repeating: 0, count: left.limbs.count + right.limbs.count)
        for (offset, factor) in left.limbs.enumerated() where factor != 0 {
            var carry: UInt64 = 0
            for (index, limb) in right.limbs.enumerated() {
                // At most (10⁹ − 1)² + 2(10⁹ − 1), below 2⁶³.
                let product = UInt64(factor) * UInt64(limb) + UInt64(limbs[offset + index]) + carry
                limbs[offset + index] = UInt32(product % base)
                carry = product / base
            }
            limbs[offset + right.limbs.count] = UInt32(carry)
        }
        return Natural(limbs: limbs)
    }

    static func *= (left: inout Natural, right: Natural) {
        left = left * right
    }

    /// The number times `factor`, which is below the base.
    func times(_ factor: UInt32) -> Natural {
        var limbs: [UInt32] = []
        limbs.reserveCapacity(self.limbs.count + 1)
        var carry: UInt64 = 0
        for limb in self.limbs {
            let product = UInt64(limb) * UInt64(factor) + carry
            limbs.append(UInt32(product % Self.base))
            carry = product / Self.base
        }
        limbs.append(UInt32(carry))
        return Natural(limbs: limbs)
    }

    /// The quotient and remainder of the number divided by `divisor`, which
    /// is above zero and below the base.
    func dividedBy(_ divisor: UInt32) -> (quotient: Natural, remainder: UInt32) {
        precondition(divisor > 0, "a division by zero reaches no natural number")
        var limbs = self.limbs
        var remainder: UInt64 = 0
        for index in limbs.indices.reversed() {
            let current = remainder * Self.base + UInt64(limbs[index])
            limbs[index] = UInt32(current / UInt64(divisor))
            remainder = current % UInt64(divisor)
        }
        return (Natural(limbs: limbs), UInt32(remainder))
    }

    /// The limb at `index`, or 0 past the top.
    func limb(_ index: Int) -> UInt32 {
        index < limbs.count ? limbs[index] : 0
    }
}

extension Natural: Comparable {
    static func < (left: Natural, right: Natural) -> Bool {
        guard left.limbs.count == right.limbs.count else { return left.limbs.count < right.limbs.count }
        for index in left.limbs.indices.reversed() where left.limbs[index] != right.limbs[index] {
            return left.limbs[index] < right.limbs[index]
        }
        return false
    }
}
