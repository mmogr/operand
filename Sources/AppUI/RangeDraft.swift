import Worksheet

/// The two ends of a slider's range as they are being typed, and why they
/// are not a range, once they have been taken for one.
struct RangeDraft: Hashable {
    var lower: String
    var upper: String
    private(set) var refusal: SliderRangeRefusal?

    /// The ends of `range`, as they are shown.
    init(_ range: SliderRange) {
        lower = range.lower.shown
        upper = range.upper.shown
    }

    /// Takes what is typed for a range, and gives it if it is another than
    /// `current`. Ends that are no range stay as they are typed, with the
    /// reason, so either can be put right.
    mutating func taken(over current: SliderRange) -> SliderRange? {
        do {
            let range = try SliderRange(from: lower, to: upper)
            self = RangeDraft(range)
            return range == current ? nil : range
        } catch {
            refusal = error
            return nil
        }
    }
}

extension PlainNumber {
    /// The number as it is shown, with the minus sign a line has.
    var shown: String { text.replacing("-", with: "−") }
}
