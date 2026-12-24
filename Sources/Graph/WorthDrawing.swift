import Plotting

extension PlotWindow {
    /// Whether a curve sampled for this window is worth drawing in `other`:
    /// it covers half or more of the width, at a scale not eight times off.
    func isWorthDrawing(in other: Self) -> Bool { Self.isWorthDrawing(across, in: other.across) }

    /// Whether a drawing of the plane is, which has to cover half of the height
    /// as well.
    func isPlaneWorthDrawing(in other: Self) -> Bool {
        isWorthDrawing(in: other) && Self.isWorthDrawing(upward, in: other.upward)
    }

    private static func isWorthDrawing(_ span: ClosedRange<Double>, in other: ClosedRange<Double>) -> Bool {
        let shared = min(span.upperBound, other.upperBound) - max(span.lowerBound, other.lowerBound)
        let length = other.upperBound - other.lowerBound
        return shared >= length / 2 && span.upperBound - span.lowerBound <= length * 8
    }
}
