import EngineInterface
import Plotting
import SwiftUI

/// A point followed along one curve, and what is said of it.
struct Trace: Equatable {
    /// The curve, as it was when the trace began.
    let curve: PlottedCurve
    /// Where the point is along the axis: a round number, exact.
    var across: DecimalText
    /// The curve's height there, or `nil` until the engine has given it.
    var height: TracedHeight?
    /// Why no height has been there for a while, if none has.
    var delay: TraceDelay?
    /// The finger's place in the view, or where it was lifted, which what is
    /// said keeps clear of. For a trace moved without one, the point's own.
    var finger: CGPoint
    /// How far across the view the point is from the finger, in points, as it
    /// was when the finger went down beside the curve.
    var reach: CGFloat = 0
    /// Whether a finger is on it.
    var isHeld: Bool
}

extension TracedHeight {
    /// The height as one of a curve that is of an approximate answer: never
    /// the whole of its value, however few digits it has.
    var approximate: Self {
        if case .value(let form, _) = self { .value(form, isApproximate: true) } else { self }
    }
}

extension Curve {
    /// The height the curve is drawn at `across`, or `nil` where it has a gap
    /// or a jump, or is not drawn as far.
    func height(at across: Double) -> Double? {
        guard let run = runs.first(where: { $0[0].across <= across && across <= $0[$0.count - 1].across }) else {
            return nil
        }
        let next = run.firstIndex { $0.across >= across } ?? 0
        guard next > 0 else { return run[0].height }
        let (start, end) = (run[next - 1], run[next])
        let along = (across - start.across) / (end.across - start.across)
        return start.height * (1 - along) + end.height * along
    }
}

extension Projection {
    /// The place on the curve nearest `point`, both in points of the view, if
    /// one is within `reach` of it.
    func nearest(to point: CGPoint, on curve: Curve, within reach: Double) -> CGPoint? {
        var nearest: (place: CGPoint, distance: Double)?
        for run in curve.runs {
            let places = run.map { CGPoint(x: across($0.across) * size.width, y: down($0.height) * size.height) }
            for (start, end) in zip(places, places.dropFirst())
            where end.x >= point.x - reach && start.x <= point.x + reach {
                let (width, height) = (end.x - start.x, end.y - start.y)
                let along =
                    ((point.x - start.x) * width + (point.y - start.y) * height)
                    / max(width * width + height * height, .leastNormalMagnitude)
                let part = min(max(along, 0), 1)
                let place = CGPoint(x: start.x + width * part, y: start.y + height * part)
                let distance = hypot(place.x - point.x, place.y - point.y)
                if distance <= nearest?.distance ?? reach { nearest = (place, distance) }
            }
        }
        return nearest?.place
    }
}
