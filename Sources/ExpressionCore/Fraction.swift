/// An exact number the native arithmetic gives: a whole number or a
/// fraction, always in lowest terms, its sign on the numerator and its
/// denominator above zero, so two equal numbers are one value.
///
/// Its numerator and its denominator each have at most `maximumDigits`
/// digits. An operation whose result would have more is refused as
/// `ArithmeticRefusal.tooLarge`, and a power is refused before it is worked
/// out when its exponent alone makes it too large (`maximumExponent`), so
/// `2^(10^9)` and `10^10^10` are refused at once and use no memory.
public struct Fraction: Hashable, Sendable {
    /// The most digits a numerator or a denominator may have: 10,000. A
    /// number typed in a tree within its bounds (10,000 nodes) has no more,
    /// `100!` has 158, and the arithmetic on two numbers this size is
    /// schoolbook multiplication and division of 1,112 limbs.
    public static let maximumDigits = 10_000
    /// The greatest exponent a power of a number other than 0, 1 and −1 may
    /// have: 40,000. Two to a greater power has more than 12,000 digits, so
    /// every such power has more than `maximumDigits` in its numerator or
    /// its denominator, and is refused without being worked out.
    static let maximumExponent = 4 * maximumDigits

    /// Whether the number is below zero; never true of zero.
    let isNegative: Bool
    /// The size of the numerator.
    let top: Natural
    /// The denominator, above zero and sharing no factor with `top`.
    let bottom: Natural

    static let zero = Fraction(isNegative: false, top: .zero, bottom: .one)
    static let one = Fraction(isNegative: false, top: .one, bottom: .one)

    /// The number with these parts, which are already in lowest terms and
    /// within the bound.
    init(isNegative: Bool, top: Natural, bottom: Natural) {
        self.isNegative = isNegative && !top.isZero
        self.top = top
        self.bottom = bottom
    }

    /// The number `isNegative`, `top` and `bottom` give, in lowest terms, or
    /// a refusal when `bottom` is zero or a part is over `maximumDigits`.
    static func reduced(isNegative: Bool, top: Natural, bottom: Natural) throws(ArithmeticRefusal) -> Fraction {
        guard !bottom.isZero else { throw .divisionByZero }
        let common = Natural.greatestCommonDivisor(top, bottom)
        guard !common.isOne else { return try bounded(isNegative: isNegative, top: top, bottom: bottom) }
        return try bounded(
            isNegative: isNegative, top: top.quotientAndRemainder(dividingBy: common).quotient,
            bottom: bottom.quotientAndRemainder(dividingBy: common).quotient)
    }

    /// The number with these parts, already in lowest terms, or `tooLarge`.
    private static func bounded(isNegative: Bool, top: Natural, bottom: Natural) throws(ArithmeticRefusal) -> Fraction {
        try checkSize(top)
        try checkSize(bottom)
        return Fraction(isNegative: isNegative, top: top, bottom: bottom)
    }

    /// Refuses `number` as `tooLarge` when it has more than `maximumDigits`.
    static func checkSize(_ number: Natural) throws(ArithmeticRefusal) {
        guard number.digitCount <= maximumDigits else { throw .tooLarge }
    }

    /// The whole number `number`, or `tooLarge`.
    init(_ number: WholeNumber) throws(ArithmeticRefusal) {
        self = try Self.bounded(isNegative: number.isNegative, top: Natural(number), bottom: .one)
    }

    /// The decimal `unscaled` times ten to the power `-scale`, exactly: `1.50`
    /// is 3/2. A decimal whose value is within the bounds is never refused
    /// for the zeros it was written with.
    init(_ unscaled: WholeNumber, scale: Int) throws(ArithmeticRefusal) {
        let zeros = min(unscaled.digits.reversed().prefix { $0 == "0" }.count, max(scale, 0), unscaled.digits.count - 1)
        let digits = WholeNumber(digits: String(unscaled.digits.dropLast(zeros)), isNegative: unscaled.isNegative)!
        let scale = scale - zeros
        guard digits.digits != "0" else {
            self = .zero
            return
        }
        guard scale > 0 else {
            guard scale >= -Self.maximumDigits, digits.digits.count - scale <= Self.maximumDigits else {
                throw .tooLarge
            }
            self = try Self.bounded(
                isNegative: digits.isNegative, top: Natural(digits) * Natural(powerOfTen: -scale), bottom: .one)
            return
        }
        // Once the zeros are off, the digits share with 10^scale at most a power
        // of 2 or of 5, so the denominator in lowest terms is at least 2^scale,
        // and a scale over the greatest exponent is too large.
        guard scale <= Self.maximumExponent else { throw .tooLarge }
        self = try Self.reduced(isNegative: digits.isNegative, top: Natural(digits), bottom: Natural(powerOfTen: scale))
    }

    /// Whether the number is whole, its denominator 1.
    public var isWhole: Bool { bottom.isOne }

    /// The numerator, with the number's sign.
    public var numerator: WholeNumber { WholeNumber(digits: top.digits, isNegative: isNegative)! }

    /// The denominator, above zero.
    public var denominator: WholeNumber { WholeNumber(digits: bottom.digits)! }

    /// The number as a structure: a whole number, or the quotient of its
    /// numerator, which carries the sign, by its denominator, as
    /// `["div",-1,2]`. Written as a tree, that is a fraction template.
    public var structure: Structure {
        isWhole ? .whole(numerator) : .operation(.div, [.whole(numerator), .whole(denominator)])
    }

    var negated: Fraction { Fraction(isNegative: !isNegative, top: top, bottom: bottom) }

    func adding(_ other: Fraction) throws(ArithmeticRefusal) -> Fraction {
        let left = top * other.bottom
        let right = other.top * bottom
        let common = bottom * other.bottom
        if isNegative == other.isNegative {
            return try Self.reduced(isNegative: isNegative, top: left + right, bottom: common)
        }
        return left >= right
            ? try Self.reduced(isNegative: isNegative, top: left - right, bottom: common)
            : try Self.reduced(isNegative: other.isNegative, top: right - left, bottom: common)
    }

    func multiplied(by other: Fraction) throws(ArithmeticRefusal) -> Fraction {
        try Self.reduced(
            isNegative: isNegative != other.isNegative, top: top * other.top, bottom: bottom * other.bottom)
    }

    /// The number divided by `other`, or `divisionByZero` when it is zero.
    func divided(by other: Fraction) throws(ArithmeticRefusal) -> Fraction {
        try Self.reduced(
            isNegative: isNegative != other.isNegative, top: top * other.bottom, bottom: bottom * other.top)
    }

    /// The number to the power `exponent`, which must be whole, or the
    /// engine is needed. A negative exponent takes the reciprocal, so a power
    /// of zero to one is a division by zero. Zero to the power zero is 1, as
    /// SymPy 1.14.0, which `python.lock` pins, gives `Integer(0)**0`, so the
    /// native answer and the engine's agree (ADR 0002). A power of 0, 1 or −1
    /// is worked out for an exponent of any size, by its sign and its
    /// parity.
    func raised(to exponent: Fraction) throws(ArithmeticRefusal) -> Fraction {
        guard exponent.isWhole else { throw .needsEngine }
        guard !exponent.top.isZero else { return .one }
        guard !top.isZero else {
            guard !exponent.isNegative else { throw .divisionByZero }
            return .zero
        }
        let sign = isNegative && !exponent.top.isEven
        let (upper, lower) = exponent.isNegative ? (bottom, top) : (top, bottom)
        guard !(upper.isOne && lower.isOne) else { return Fraction(isNegative: sign, top: upper, bottom: lower) }
        guard let count = exponent.top.small, count <= Self.maximumExponent else { throw .tooLarge }
        return Fraction(isNegative: sign, top: try Self.power(upper, count), bottom: try Self.power(lower, count))
    }

    /// `base` to the power `count`, by repeated squaring. Every square and
    /// partial product is at most the power itself, so one over
    /// `maximumDigits` means the power is, and it is refused there.
    private static func power(_ base: Natural, _ count: Int) throws(ArithmeticRefusal) -> Natural {
        var result = Natural.one
        var square = base
        var rest = count
        while true {
            if !rest.isMultiple(of: 2) {
                result *= square
                try checkSize(result)
            }
            rest /= 2
            guard rest > 0 else { return result }
            square *= square
            try checkSize(square)
        }
    }
}
