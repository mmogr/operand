/// A layer of the icon: the colour of each pixel of the canvas, and how much
/// of the pixel it covers.
///
/// Each is worked out from the pixel's distance to the line's middle, with no
/// path stroked, so an edge is smooth, the colour follows the line without a
/// step, and the same pixels come of any Mac.
enum Layer: String, CaseIterable {
    /// The line from its lower right end, under the crossing and round the O.
    case under
    /// The shadow of `over` on `under`, and nothing where there is no line.
    case shadow
    /// The rest of it, over the crossing and out to its upper right end.
    case over

    static let size = 1024
    var file: String { rawValue + ".png" }

    /// Where the line passes from one layer to the other, on the far side of
    /// the O. `under` goes on for a little beneath `over`, a little narrower,
    /// so no ground shows between them at any size.
    private static let join = 0.0
    private static let tongue = 0.05
    private static let tuck = 3.0

    /// The part of the line that casts a shadow: that near the crossing.
    private static let casting = 0.6...Curve.end
    /// The shadow is as dark as `shadowDepth` to `shadowStart` from the middle
    /// of the strand that casts it, beneath that strand, and fades smoothly
    /// to nothing at `shadowReach`.
    private static let shadowDepth = 0.85
    private static let shadowStart = 26.0
    private static let shadowReach = 112.0

    /// The layer's pixels, row by row, each red, green, blue and coverage.
    func pixels() -> [UInt8] {
        var bytes = [UInt8](repeating: 0, count: Layer.size * Layer.size * 4)
        for row in 0..<Layer.size {
            for column in 0..<Layer.size {
                let point = SIMD2(Double(column) + 0.5, Double(row) + 0.5)
                guard let (colour, coverage) = pixel(at: point) else { continue }
                let start = (row * Layer.size + column) * 4
                for channel in 0..<3 { bytes[start + channel] = Layer.byte(colour[channel]) }
                bytes[start + 3] = Layer.byte(coverage * 255)
            }
        }
        return bytes
    }

    private func pixel(at point: SIMD2<Double>) -> (colour: SIMD3<Double>, coverage: Double)? {
        let reach = Curve.halfWidth + 0.5
        let part = self == .over ? Layer.join...Curve.end : -Curve.end...(Layer.join + Layer.tongue)
        guard let near = Curve.nearest(to: point, in: part, within: reach) else { return nil }
        let colour = Palette.line(at: (near.t / Curve.end + 1) / 2)
        switch self {
        case .over:
            // The end at the join is cut square, where the other layer begins.
            guard near.t > Layer.join else { return nil }
            return (colour, min(reach - near.distance, 1))
        case .under:
            let edge = near.t > Layer.join ? reach - Layer.tuck : reach
            guard near.distance < edge, near.t < part.upperBound else { return nil }
            return (colour, min(edge - near.distance, 1))
        case .shadow:
            return (Palette.shadow, Layer.shadow(at: point) * min(reach - near.distance, 1))
        }
    }

    /// How much of the light the strand above keeps from `point`.
    private static func shadow(at point: SIMD2<Double>) -> Double {
        guard let near = Curve.nearest(to: point, in: casting, within: shadowReach) else { return 0 }
        let fade = min(max((shadowReach - near.distance) / (shadowReach - shadowStart), 0), 1)
        return shadowDepth * fade * fade * fade * (fade * (fade * 6 - 15) + 10)
    }

    private static func byte(_ value: Double) -> UInt8 {
        UInt8(min(max(value, 0), 255).rounded())
    }
}
