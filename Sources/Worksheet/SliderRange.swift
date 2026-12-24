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

    /// How far along the range `number` is, from 0 at its start to 1 at its
    /// end.
    public func fraction(of number: PlainNumber) -> Double {
        Double(clamped(number).ticks - lower.ticks) / Double(upper.ticks - lower.ticks)
    }

    /// The number the slider gives `fraction` of the way along.
    public func number(at fraction: Double) -> PlainNumber {
        nearest(to: lower.value + fraction * (upper.value - lower.value))
    }

    /// The number one adjustment from `number`, as VoiceOver makes with a
    /// swipe: five steps, so 1 in the range a slider starts with.
    public func adjusted(_ number: PlainNumber, upward: Bool) -> PlainNumber {
        let change = upward ? 5 * step : -5 * step
        return nearest(to: Double(number.ticks + change) / Double(PlainNumber.ticksInOne))
    }

    /// The numbers the slider gives that take the most room to write are
    /// among these: its ends, and a step in from each.
    public var longestToWrite: [PlainNumber] {
        [lower, upper]
            + [lower.ticks + step, upper.ticks - step].map {
                nearest(to: Double($0) / Double(PlainNumber.ticksInOne))
            }
    }

    /// How many digits after the point the step has, which is as many as any
    /// multiple of it needs.
    var places: Int { PlainNumber(ticks: step).places }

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
