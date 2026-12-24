import ExpressionCore

/// One number typed as it is, a whole number or a decimal with a minus or
/// without, of at most `maximumDigits` digits before the point and as many
/// after it: what a slider holds, and what it writes. It is held as a whole
/// number of tenths, hundredths and so on, so it is always exactly the
/// number typed, and two equal numbers are one value: `2.50` is `2.5`.
public struct PlainNumber: Hashable, Sendable {
    /// The most digits before the point, and the most after it.
    public static let maximumDigits = 9

    /// The digits, with no zero at the end of those after the point, and how
    /// many come after the point.
    let units: Int
    let places: Int

    static let one = PlainNumber(ticks: ticksInOne)

    /// The number `structure` is, or `nil` when it is anything else, such as
    /// `1/2`, or has too many digits. `0` and `−0` differ as they are typed,
    /// and `−0` is a product.
    public init?(_ structure: Structure) {
        let (digits, places): (WholeNumber, Int)
        switch structure {
        case .whole(let number): (digits, places) = (number, 0)
        case .decimal(let unscaled, let scale): (digits, places) = (unscaled, scale)
        default: return nil
        }
        // A number too long to be one is refused before its zeros are
        // counted, and so is a scale below 0, which no typed decimal has.
        guard places >= 0, digits.digits.count + places <= 4 * Self.maximumDigits else { return nil }
        let zeros = min(digits.digits.reversed().prefix { $0 == "0" }.count, places)
        self.init(digits: digits.digits.dropLast(zeros), places: places - zeros, isNegative: digits.isNegative)
    }

    /// The number written as `text`, with `-` or `−` before a negative one.
    public init?(text: String) {
        let isNegative = text.hasPrefix("-") || text.hasPrefix("−")
        let parts = (isNegative ? text.dropFirst() : text[...]).split(separator: ".", omittingEmptySubsequences: false)
        guard (1...2).contains(parts.count), parts.allSatisfy({ !$0.isEmpty }) else { return nil }
        let after = parts.count == 2 ? parts[1] : ""
        guard let digits = WholeNumber(digits: String(parts[0] + after), isNegative: isNegative) else { return nil }
        self.init(after.isEmpty ? .whole(digits) : .decimal(digits, scale: after.count))
    }

    private init?(digits: Substring, places: Int, isNegative: Bool) {
        guard places <= Self.maximumDigits, let size = Int(digits.isEmpty ? "0" : digits),
            size < Self.power(Self.maximumDigits + places)
        else { return nil }
        units = isNegative ? -size : size
        self.places = size == 0 ? 0 : places
    }

    /// The number, as a structure.
    public var structure: Structure { structure(places: 0) }

    /// The number, as a structure with at least `least` digits after the
    /// point: 2 with one is `2.0`.
    func structure(places least: Int) -> Structure {
        let scale = max(places, least)
        let size = units.magnitude * UInt(Self.power(scale - places))
        let digits = WholeNumber(digits: String(size), isNegative: units < 0)!
        return scale == 0 ? .whole(digits) : .decimal(digits, scale: scale)
    }

    /// The number in digits, with `-` before a negative one.
    public var text: String {
        let digits = String(units.magnitude)
        let padded = String(repeating: "0", count: max(places + 1 - digits.count, 0)) + digits
        return (units < 0 ? "-" : "") + padded.dropLast(places) + (places == 0 ? "" : "." + padded.suffix(places))
    }

    /// The double nearest it.
    public var value: Double { Double(text) ?? 0 }

    /// How many ticks, each 10^−9, are in 1. Every number here is a whole
    /// number of them.
    static let ticksInOne = power(maximumDigits)

    var ticks: Int { units * Self.power(Self.maximumDigits - places) }

    /// The number that is `ticks` ticks, below 10^18.
    init(ticks: Int) {
        var (units, places) = (ticks, Self.maximumDigits)
        while places > 0, units.isMultiple(of: 10) {
            units /= 10
            places -= 1
        }
        self.units = units
        self.places = units == 0 ? 0 : places
    }

    /// How many digits are before the point: none for a number below 1.
    var digitsBeforePoint: Int {
        let whole = units.magnitude / UInt(Self.power(places))
        return whole == 0 ? 0 : String(whole).count
    }

    static func power(_ exponent: Int) -> Int {
        (0..<exponent).reduce(1) { power, _ in power * 10 }
    }
}

extension PlainNumber: Comparable {
    public static func < (left: PlainNumber, right: PlainNumber) -> Bool { left.ticks < right.ticks }
}
