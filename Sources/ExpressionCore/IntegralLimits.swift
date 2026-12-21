/// A definite integral's limits, both present or the integral is indefinite.
public struct IntegralLimits: Hashable, Sendable {
    public var lower: Slot
    public var upper: Slot

    public init(lower: Slot, upper: Slot) {
        self.lower = lower
        self.upper = upper
    }
}
