import ExpressionCore

/// A number of the form units × 10^exponent, held as two whole numbers, so
/// it is written exactly: 0.3 is 3 tenths, and never 0.30000000000000004.
public struct DecimalText: Hashable, Sendable {
    /// The digits, with no zero at their end, and the power of ten they
    /// count.
    let units: Int
    let exponent: Int

    init(units: Int, exponent: Int) {
        var (units, exponent) = (units, units == 0 ? 0 : exponent)
        while units != 0, units.isMultiple(of: 10) {
            units /= 10
            exponent += 1
        }
        self.units = units
        self.exponent = exponent
    }

    /// `value` to the nearest multiple of 10^exponent, or `nil` when that
    /// has more digits than an `Int` holds.
    init?(_ value: Double, toPower exponent: Int) {
        guard let units = Int(exactly: (value / Self.power(exponent)).rounded()) else { return nil }
        self.init(units: units, exponent: exponent)
    }

    /// The digits of a decimal form, which are all of them. A decimal form has
    /// ten or fewer.
    public init(_ form: DecimalForm) {
        let units = Int(form.digits) ?? 0
        self.init(units: form.isNegative ? -units : units, exponent: form.exponent - form.digits.count + 1)
    }

    /// The number itself, as an expression holds it.
    public var structure: Structure {
        let zeros = String(repeating: "0", count: max(0, exponent))
        guard let number = WholeNumber(digits: digits + zeros, isNegative: units < 0) else {
            preconditionFailure("The digits of a number are digits")
        }
        return exponent < 0 ? .decimal(number, scale: -exponent) : .whole(number)
    }

    /// The nearest number to it.
    public var value: Double { Double("\(units)e\(exponent)") ?? 0 }

    /// As it is drawn: in full from 0.0001 to 9,999,999, and past those as
    /// digits and a power of ten, 1.5×10⁷.
    public var text: String {
        guard let parts = scientific else { return sign("−") + plain }
        return sign("−") + parts.digits + "×10" + Self.raised(parts.power)
    }

    /// As VoiceOver reads it.
    public var spoken: String {
        guard let parts = scientific else { return sign("minus ") + plain }
        return sign("minus ") + parts.digits + " times 10 to the power "
            + (parts.power < 0 ? "minus " : "") + String(abs(parts.power))
    }

    private var digits: String { String(units.magnitude) }

    private func sign(_ minus: String) -> String { units < 0 ? minus : "" }

    private var plain: String {
        guard exponent < 0 else { return digits + String(repeating: "0", count: exponent) }
        let padded = String(repeating: "0", count: max(0, 1 - exponent - digits.count)) + digits
        return padded.dropLast(-exponent) + "." + padded.suffix(-exponent)
    }

    /// The digits with a point after the first, and the power of ten, when
    /// it is written so.
    private var scientific: (digits: String, power: Int)? {
        let power = exponent + digits.count - 1
        guard units != 0, !(-4...6).contains(power) else { return nil }
        let rest = digits.dropFirst()
        return (digits.prefix(1) + (rest.isEmpty ? "" : "." + rest), power)
    }

    private static func raised(_ power: Int) -> String {
        let raised: [Character] = ["⁰", "¹", "²", "³", "⁴", "⁵", "⁶", "⁷", "⁸", "⁹"]
        return (power < 0 ? "⁻" : "") + String(String(abs(power)).compactMap(\.wholeNumberValue).map { raised[$0] })
    }

    /// 10^exponent, the nearest number to it.
    static func power(_ exponent: Int) -> Double { Double("1e\(exponent)") ?? 0 }

    /// The greatest power of ten no more than `value`, which is above 0.
    static func power(under value: Double) -> Int {
        // The power of two under it gives one that is never too great.
        var exponent = Int((Double(value.exponent) * 0.301_029_995_663_981_2).rounded(.down)) - 1
        while power(exponent + 1) <= value { exponent += 1 }
        return exponent
    }
}
