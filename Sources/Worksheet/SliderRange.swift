/// The numbers a slider goes between, both of which it reaches. It goes from
/// one to the other in round steps, each 1, 2 or 5 times a power of ten, so
/// what it gives is a short decimal. A step is at most a hundredth of the
/// range, but for one so narrow beside its ends, or beside 10^−9, that a
/// hundredth is finer than a slider's numbers are told apart: 0 to
/// 0.00000005 has fifty.
public struct SliderRange: Hashable, Sendable {
    public let lower: PlainNumber
    public let upper: PlainNumber

    /// The range a slider starts with: −10 to 10.
    public static let starting = SliderRange(
        holding: PlainNumber(ticks: -10 * PlainNumber.ticksInOne), PlainNumber(ticks: 10 * PlainNumber.ticksInOne))

    /// The range from `lower` to `upper`, or why there is none.
    public init(from lower: PlainNumber, to upper: PlainNumber) throws(SliderRangeRefusal) {
        guard lower != upper else { throw .empty }
        guard lower < upper else { throw .reversed }
        (self.lower, self.upper) = (lower, upper)
    }

    /// The range with its ends as they are typed, or why there is none.
    public init(from lower: String, to upper: String) throws(SliderRangeRefusal) {
        guard let lower = PlainNumber(text: lower), let upper = PlainNumber(text: upper) else { throw .notNumbers }
        try self.init(from: lower, to: upper)
    }

    /// The least and the greatest, which differ.
    private init(holding lower: PlainNumber, _ upper: PlainNumber) {
        (self.lower, self.upper) = (lower, upper)
    }

    /// The range, made wider to reach `number` if that is outside it.
    func reaching(_ number: PlainNumber) -> SliderRange {
        SliderRange(holding: min(lower, number), max(upper, number))
    }

    /// `number`, or the end nearer to it if it is outside.
    func clamped(_ number: PlainNumber) -> PlainNumber {
        min(max(number, lower), upper)
    }

    /// The number the slider gives at `value`: the multiple of the step
    /// nearest it, or an end where that is past one.
    public func nearest(to value: Double) -> PlainNumber {
        let step = step
        let held = min(max(value.isNaN ? lower.value : value, lower.value), upper.value)
        guard held > lower.value else { return lower }
        guard held < upper.value else { return upper }
        let count = (held / (Double(step) / Double(PlainNumber.ticksInOne))).rounded()
        return PlainNumber(ticks: min(max(Int(count) * step, lower.ticks), upper.ticks))
    }

    /// The step, in ticks. It is not so small that a multiple of it inside
    /// the range has more than 15 digits, so the nearest double is told from
    /// the next one's.
    var step: Int {
        let most = (upper.ticks - lower.ticks) / 100
        let digits = max(lower.digitsBeforePoint, upper.digitsBeforePoint)
        var power = PlainNumber.power(max(digits - 6, 0))
        while power * 10 <= most { power *= 10 }
        return [5, 2].map { $0 * power }.first { $0 <= most } ?? power
    }
}

/// Why two numbers are not the ends of a slider's range.
public enum SliderRangeRefusal: Error, Hashable, Sendable {
    /// One is not a number a slider can hold.
    case notNumbers
    case empty
    case reversed

    /// What is said beside the range.
    public var sentence: String {
        switch self {
        case .notNumbers:
            "Each end is one number below a billion, with at most \(PlainNumber.maximumDigits) decimal places."
        case .empty: "The two ends are the same number, so the slider has nowhere to go."
        case .reversed: "The range starts above where it ends."
        }
    }
}
