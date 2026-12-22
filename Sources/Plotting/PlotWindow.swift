/// The part of the plane a graph shows: a span of x and a span of y. A pan
/// and a zoom each give a window and change nothing else.
///
/// Each span is wide enough to hold `minimumSteps` doubles, so samples taken
/// across it are distinct and what separates them is the function and not
/// the rounding of x, and no wider than `maximumLength`. A window that would
/// break either rule does not exist, and a pan or a zoom that would lead to
/// one gives the window it started from.
public struct PlotWindow: Hashable, Sendable {
    /// The span of x.
    public let across: ClosedRange<Double>
    /// The span of y.
    public let upward: ClosedRange<Double>

    static let minimumSteps = 1_048_576.0
    static let minimumLength = 1e-280
    static let maximumLength = 1e280

    /// The window over the spans, or `nil` if a span is too short, too
    /// long or not finite.
    public init?(across: ClosedRange<Double>, upward: ClosedRange<Double>) {
        guard Self.isUsable(across), Self.isUsable(upward) else { return nil }
        self.across = across
        self.upward = upward
    }

    /// The window moved by a distance along each axis.
    public func panned(across distance: Double, upward rise: Double) -> Self {
        Self(across: Self.moved(across, by: distance), upward: Self.moved(upward, by: rise)) ?? self
    }

    /// The window with each span divided by its factor, with `fixed`
    /// left where it is on the screen: a factor above 1 shows
    /// less of the plane, larger.
    public func zoomed(across factor: Double, upward other: Double, about fixed: Curve.Point) -> Self {
        guard factor > 0, other > 0 else { return self }
        return Self(
            across: Self.scaled(across, by: factor, about: fixed.across),
            upward: Self.scaled(upward, by: other, about: fixed.height)) ?? self
    }

    private static func isUsable(_ span: ClosedRange<Double>) -> Bool {
        let length = span.upperBound - span.lowerBound
        let step = max(abs(span.lowerBound), abs(span.upperBound)).ulp
        return length >= max(minimumLength, step * minimumSteps) && length <= maximumLength
    }

    private static func moved(_ span: ClosedRange<Double>, by distance: Double) -> ClosedRange<Double> {
        ordered(span.lowerBound + distance, span.upperBound + distance)
    }

    private static func scaled(
        _ span: ClosedRange<Double>, by factor: Double, about fixed: Double
    ) -> ClosedRange<Double> {
        ordered(fixed + (span.lowerBound - fixed) / factor, fixed + (span.upperBound - fixed) / factor)
    }

    /// The span between two ends, or one no window has when they are not two
    /// numbers in order.
    private static func ordered(_ lower: Double, _ upper: Double) -> ClosedRange<Double> {
        lower < upper ? lower...upper : 0...0
    }
}
