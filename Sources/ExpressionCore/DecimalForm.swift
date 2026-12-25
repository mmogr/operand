/// An exact number's decimal form: the number to `significantDigits`
/// significant digits, marked approximate unless the digits shown are the
/// whole of it. `1/4` is `0.25`; `1/3` is `≈ 0.3333333333`; a decimal that
/// ends but has more digits than are shown, as `1/2^20`, is cut short and
/// marked approximate too.
///
/// The digits are rounded from the exact number, never from a floating-point
/// value: to the nearest, and a tie away from zero, so `2/3` is
/// `≈ 0.6666666667`, 1.0000000005 is `≈ 1.000000001` and -1.0000000005 is
/// `≈ -1.000000001`. Trailing zeros are not shown.
///
/// It is written as C's `%g` writes it with the same precision, its
/// exponent written `×10^`: in place when the first digit's power of ten is
/// from −4 up to one less than `significantDigits`, as `0.00012345` and
/// `9999999999`, and otherwise as one digit, a point and the rest, times a
/// power of ten, as `9.332621544×10^157` for 100!.
public struct DecimalForm: Hashable, Sendable {
    /// How many significant digits a decimal form shows: 10.
    public static let significantDigits = 10

    /// Whether the number is below zero.
    public let isNegative: Bool
    /// The significant digits shown, with no zero at the end unless the
    /// number is 0.
    public let digits: String
    /// The power of ten of the first digit: 1/4 is 2 and 5 with the
    /// exponent −1.
    public let exponent: Int
    /// Whether the digits shown are not the whole of the number.
    public let isApproximate: Bool

    public init(_ number: Fraction) {
        isNegative = number.isNegative
        guard !number.top.isZero else {
            (digits, exponent, isApproximate) = ("0", 0, false)
            return
        }
        var exponent = Self.leadingPower(of: number)
        let shift = Self.significantDigits - 1 - exponent
        let (scaledTop, scaledBottom) =
            shift >= 0
            ? (number.top * Natural(powerOfTen: shift), number.bottom)
            : (number.top, number.bottom * Natural(powerOfTen: -shift))
        var (shown, remainder) = scaledTop.quotientAndRemainder(dividingBy: scaledBottom)
        if remainder + remainder >= scaledBottom { shown = .one + shown }
        if shown == Natural(powerOfTen: Self.significantDigits) {
            shown = Natural(powerOfTen: Self.significantDigits - 1)
            exponent += 1
        }
        var shownDigits = shown.digits
        while shownDigits.count > 1, shownDigits.last == "0" { shownDigits.removeLast() }
        digits = shownDigits
        self.exponent = exponent
        isApproximate = !remainder.isZero
    }

    /// The power of ten of the first digit of `number`, which is not zero.
    private static func leadingPower(of number: Fraction) -> Int {
        // The number is at least ten to the power `estimate` − 1 and below ten
        // to the power `estimate` + 1.
        let estimate = number.top.digitCount - number.bottom.digitCount
        let reaches =
            estimate >= 0
            ? number.top >= number.bottom * Natural(powerOfTen: estimate)
            : number.top * Natural(powerOfTen: -estimate) >= number.bottom
        return reaches ? estimate : estimate - 1
    }

    /// The form as text, with `≈` and a space before it when it is
    /// approximate and `-` before a negative number.
    public var text: String {
        (isApproximate ? "≈ " : "") + number
    }

    /// The number as text without the mark: `-` before a negative number,
    /// then its digits, so a view that draws the mark its own way draws it
    /// once.
    public var number: String {
        (isNegative ? "-" : "") + unsigned
    }

    /// Whether it is written in place, and not with a power of ten.
    public var isInPlace: Bool { -4 <= exponent && exponent < Self.significantDigits }

    private var unsigned: String {
        guard isInPlace else {
            let rest = digits.dropFirst()
            return digits.prefix(1) + (rest.isEmpty ? "" : "." + rest) + "×10^" + String(exponent)
        }
        guard exponent >= 0 else { return "0." + String(repeating: "0", count: -exponent - 1) + digits }
        let whole = digits + String(repeating: "0", count: max(0, exponent + 1 - digits.count))
        let point = whole.index(whole.startIndex, offsetBy: exponent + 1)
        return whole[point...].isEmpty ? whole : whole[..<point] + "." + whole[point...]
    }
}
