import SwiftUI

/// A curve and the line it is drawn with.
struct CurveLayer {
    let curve: PlottedCurve
    let stroke: StrokeStyle
}

extension GraphModel {
    /// The curves from the lowest to the uppermost. Those with fewer gaps in
    /// their lines are lower, so that where two run together, as two that are
    /// the same do all along, the lower shows through the gaps of the upper.
    ///
    /// Two that are shown to be the same and have the same dash have none for
    /// that, so the upper one's dashes are moved along to fall between the
    /// other's, and a solid line is given gaps.
    var layers: [CurveLayer] {
        let sorted = curves.enumerated().sorted { one, other in
            (one.element.stroke.gaps, one.offset) < (other.element.stroke.gaps, other.offset)
        }.map(\.element)
        return sorted.enumerated().map { place, curve in
            let covered = sorted[..<place].count { $0.style.dash == curve.style.dash && isLike($0, curve) }
            return CurveLayer(curve: curve, stroke: covered == 0 ? curve.stroke : curve.style.stroke(over: covered))
        }
    }

    private func isLike(_ one: PlottedCurve, _ other: PlottedCurve) -> Bool {
        alike[[one.id, other.id]] != nil || alike[[other.id, one.id]] != nil
    }
}

extension StrokeStyle {
    /// How much of the line is left out, from none to nearly all.
    fileprivate var gaps: CGFloat {
        guard !dash.isEmpty else { return 0 }
        let left = stride(from: 1, to: dash.count, by: 2).reduce(0) { $0 + dash[$1] }
        return left / dash.reduce(0, +)
    }
}

extension CurveStyle {
    /// The line over `count` others that are the same curve with the same dash.
    fileprivate func stroke(over count: Int) -> StrokeStyle {
        var stroke = stroke
        if dash.isEmpty {
            stroke.dash = [9, 9 * CGFloat(count * count)]
        } else {
            stroke.dashPhase = dash.reduce(0, +) * CGFloat(count) / CGFloat(count + 1)
        }
        return stroke
    }
}
