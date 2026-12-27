/// The mark: one line along y² = x²(x + 1), stretched up a little, which
/// closes into an O, crosses itself as an x and opens out into two arms.
///
/// The curve is followed by `t`: x = t² − 1 and y = 1.2·t(t² − 1). It crosses
/// itself at t = −1 and t = 1, and is furthest left at t = 0. A point is in
/// the canvas's units, down from the top left.
enum Curve {
    /// Where the line ends: from −`end`, at the lower right, to `end`, at the
    /// upper right.
    static let end = 1.235
    static let halfWidth = 56.0
    /// Half way between where the line's area is in the middle of the canvas
    /// and where its two sides are as far from the canvas's.
    static let crossing = SIMD2(600.0, 512.0)
    static let scale = SIMD2(392.0, -392.0 * 1.2)

    static func point(_ along: Double) -> SIMD2<Double> {
        let across = along * along - 1
        return crossing + scale * SIMD2(across, along * across)
    }

    /// The distance from `point` to the line's middle between `range`'s ends,
    /// and the `t` it is nearest at; nil where it is further than `reach`.
    ///
    /// The nearest of a few places along the line is taken, then moved to
    /// where the line from it to the point is square to the curve.
    static func nearest(
        to point: SIMD2<Double>, in range: ClosedRange<Double>, within reach: Double
    ) -> (distance: Double, t: Double)? {
        let steps = 24
        let step = (range.upperBound - range.lowerBound) / Double(steps)
        var found = range.lowerBound
        var least = Double.infinity
        for index in 0...steps {
            let place = range.lowerBound + Double(index) * step
            let away = Curve.point(place) - point
            let square = (away * away).sum()
            if square < least { (least, found) = (square, place) }
        }
        // No place on the line is further than half a step from one of these,
        // which is less than 1,000 units for each 1 of `t`.
        let slack = step * 1000
        guard least < (reach + slack) * (reach + slack) else { return nil }
        for _ in 0..<8 {
            let away = Curve.point(found) - point
            let slope = scale * SIMD2(2 * found, 3 * found * found - 1)
            let bend = scale * SIMD2(2, 6 * found)
            let turn = (slope * slope).sum() + (away * bend).sum()
            guard turn > 0 else { break }
            found = min(max(found - (away * slope).sum() / turn, range.lowerBound), range.upperBound)
        }
        let away = Curve.point(found) - point
        let distance = (away * away).sum().squareRoot()
        return distance < reach ? (distance, found) : nil
    }
}
