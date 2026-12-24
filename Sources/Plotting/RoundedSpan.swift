/// The ends of a span of numbers in few digits, both inside it: what is so all
/// along the span is so all along this.
public struct RoundedSpan: Hashable, Sendable {
    public let lower: DecimalText
    public let upper: DecimalText

    /// Rounds each end inward by less than a fiftieth of the span, to three
    /// digits or fewer unless the span is far narrower than its distance from
    /// 0. It is `nil` for an empty one, or one with no end.
    public init?(inside span: Range<Double>) {
        guard !span.isEmpty, (span.upperBound - span.lowerBound).isFinite else { return nil }
        let exponent = DecimalText.power(under: (span.upperBound - span.lowerBound) / 50)
        let step = DecimalText.power(exponent)
        guard step > 0, let first = Int(exactly: (span.lowerBound / step).rounded()),
            let last = Int(exactly: (span.upperBound / step).rounded())
        else { return nil }
        let ends = [(first, 1), (last, -1)].map { units, inward in
            let nearest = DecimalText(units: units, exponent: exponent)
            return (span.lowerBound...span.upperBound).contains(nearest.value)
                ? nearest : DecimalText(units: units + inward, exponent: exponent)
        }
        (lower, upper) = (ends[0], ends[1])
    }
}
