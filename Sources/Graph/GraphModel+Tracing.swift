import EngineInterface
import Plotting
import SwiftUI

/// Tracing: a finger held on or near a curve moves a point along it, and what
/// is said of the point stays once the finger is lifted, until the graph is
/// next touched, the curve changes or the window moves.
///
/// The point moves at once along the curve as it is drawn. What is said of its
/// height never comes from there: it is asked for, at the round number the
/// point is at, and is not said until it comes.
///
/// A finger that brings the point to a marked point's dot selects that point,
/// whose own label is shown until the finger goes past it, or for good if it
/// is lifted there. A finger so fast that no place it is seen at is by the dot
/// goes over it, and the point is at a number beyond.
extension GraphModel {
    /// How near a curve a finger must be to hold it, in points: half the
    /// least height of a thing to be touched.
    static let grasp = 22.0
    /// How near a dot the point traced must be to be on it, in points: about
    /// half a dot, so that the heights between dots can be read. It is a choice.
    static let snap = 6.0
    /// How many steps cross the view when a trace is moved a step at a time,
    /// at most.
    static let steps = 40.0

    /// The curve nearest `point`, and the place on it, if one is near enough
    /// to be held.
    func curve(near point: CGPoint) -> (curve: PlottedCurve, place: CGPoint)? {
        guard let projection else { return nil }
        var nearest: (curve: PlottedCurve, place: CGPoint)?
        var reach = Self.grasp
        for curve in curves where curve.height != nil {
            guard let drawn = drawn[curve.id]?.curve,
                let place = projection.nearest(to: point, on: drawn, within: reach)
            else { continue }
            nearest = (curve, place)
            reach = hypot(place.x - point.x, place.y - point.y)
        }
        return nearest
    }

    /// Follows the curve nearest a finger held at `point`, if one is near it.
    func trace(from point: CGPoint) {
        guard let size, let (curve, place) = curve(near: point),
            let across = round(min(max(place.x, 0), size.width))
        else { return }
        follow(Trace(curve: curve, across: across, finger: point, reach: place.x - point.x, isHeld: true))
    }

    /// Moves the point with the finger, now at `point`. It stays on its own
    /// curve, however near another is, and in the view.
    func trace(to point: CGPoint) {
        guard var trace, trace.isHeld, let size else { return }
        trace.finger = CGPoint(x: min(max(point.x, 0), size.width), y: min(max(point.y, 0), size.height))
        guard let across = round(min(max(point.x + trace.reach, 0), size.width)) else { return }
        trace.across = across
        follow(trace)
    }

    /// The finger is lifted: the point and what is said of it stay.
    func leaveTrace() {
        if selected == nil { trace?.isHeld = false } else { endTrace() }
    }

    /// The graph is touched: a trace left there goes. One with a finger on it
    /// is not touched by another.
    func touch() {
        if trace?.isHeld == false { endTrace() }
    }

    /// Moves the point on `curve` by `count` steps along the axis, from the
    /// middle of the view if it is not traced yet, as far as the view's edges.
    func trace(_ curve: PlottedCurve, by count: Int) {
        guard let next = stepped(curve, by: count) else { return }
        clearSelection()
        show(next)
    }

    /// The trace of `curve` `count` steps from the one there, if it is of the
    /// curve, or from the middle of the view.
    func stepped(_ curve: PlottedCurve, by count: Int) -> Trace? {
        guard let size, let projection, curve.height != nil else { return nil }
        let span = window.across
        let step = DecimalStep(atLeast: (span.upperBound - span.lowerBound) / Self.steps)
        let start = trace?.curve.id == curve.id ? trace?.across.value : nil
        let middle = projection.place(at: CGPoint(x: size.width / 2, y: 0)).across
        guard let from = step.nearest(to: start ?? middle),
            let across = step.nearest(to: from.value + Double(count) * step.value), span.contains(across.value)
        else { return nil }
        var next = Trace(curve: curve, across: across, finger: .zero, isHeld: false)
        next.finger = place(of: next) ?? CGPoint(x: projection.across(across.value) * size.width, y: size.height / 2)
        return next
    }

    /// Where the point of `trace` is in the view, or `nil` where its curve has
    /// none.
    func place(of trace: Trace) -> CGPoint? {
        guard let size, let projection, let height = drawn[trace.curve.id]?.curve.height(at: trace.across.value) else {
            return nil
        }
        return CGPoint(x: projection.across(trace.across.value) * size.width, y: projection.down(height) * size.height)
    }

    /// The round number at `place` across the view, no finer than a point of
    /// it.
    private func round(_ place: CGFloat) -> DecimalText? {
        guard let point = pointAcross, let projection else { return nil }
        return DecimalStep(atLeast: point).nearest(to: projection.place(at: CGPoint(x: place, y: 0)).across)
    }

    private var projection: Projection? { size.map { Projection(window: window, size: $0) } }

    /// How much of the axis is a point of the view.
    private var pointAcross: Double? { projection?.lengths(of: CGSize(width: 1, height: 0)).across }

    /// Shows `trace`, a finger's, or the marked point it is on. Nothing is
    /// asked for a height that is not shown.
    func follow(_ trace: Trace) {
        guard let dot = dot(under: trace) else {
            let wasOnDot = selection != nil
            clearSelection()
            return show(trace, isNew: wasOnDot)
        }
        reader.stop()
        if dot != selectedPlace { selection = dot.id }
        self.trace = trace
        self.trace?.height = nil
        self.trace?.delay = nil
    }

    /// Shows `trace`, and asks for its height unless it is the one there.
    private func show(_ trace: Trace, isNew: Bool = false) {
        guard let height = trace.curve.height, let point = pointAcross else { return }
        var trace = trace
        let isThere = !isNew && self.trace?.curve == trace.curve && self.trace?.across == trace.across
        trace.height = isThere ? self.trace?.height : nil
        trace.delay = self.trace?.delay
        self.trace = trace
        if !isThere {
            reader.ask(.init(curve: trace.curve.id, height: height, across: trace.across, hair: point / 1_000))
        }
    }
}
