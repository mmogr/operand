/// A step of 1, 2 or 5 times a power of ten, the numbers a person reads along
/// an axis: a graph's grid is one of them apart, and its trace moves by one.
public struct DecimalStep: Hashable, Sendable {
    let leading: Int
    let exponent: Int

    private init(leading: Int, exponent: Int) {
        self.leading = leading
        self.exponent = exponent
    }

    /// The smallest that is `length`, which is above 0, or more.
    public init(atLeast length: Double) {
        var step = Self(leading: 1, exponent: DecimalText.power(under: length))
        while step.value < length { step = step.next }
        self = step
    }

    public var value: Double { DecimalText(units: leading, exponent: exponent).value }

    var next: Self {
        switch leading {
        case 1: Self(leading: 2, exponent: exponent)
        case 2: Self(leading: 5, exponent: exponent)
        default: Self(leading: 1, exponent: exponent + 1)
        }
    }

    /// Its multiple nearest `number`, or `nil` when that has more digits than
    /// an `Int` holds.
    public func nearest(to number: Double) -> DecimalText? {
        guard let count = Int(exactly: (number / value).rounded()) else { return nil }
        let (units, overflows) = count.multipliedReportingOverflow(by: leading)
        return overflows ? nil : DecimalText(units: units, exponent: exponent)
    }
}
