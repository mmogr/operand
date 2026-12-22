/// A curve as it is drawn: separate runs of points, each run joined up and
/// no run joined to another. It is a drawing and never a result (ADR 0002).
public struct Curve: Hashable, Sendable {
    /// The runs from left to right, each of two points or more, with x
    /// rising from one point to the next and from one run to the next.
    public let runs: [[Point]]

    public struct Point: Hashable, Sendable {
        /// The value of x.
        public let across: Double
        /// The value of y there, finite, and often far outside the window beside an asymptote.
        public let height: Double

        public init(across: Double, height: Double) {
            self.across = across
            self.height = height
        }
    }
}

/// A curve's height at one x: `nil` where the function has no real value.
struct Sample: Hashable {
    let across: Double
    let height: Double?
}
