import SwiftUI

/// Puts one view beside a finger, or a point no finger is on, inside the view
/// it is in.
struct BesideFinger: Layout {
    let finger: CGPoint?
    let point: CGPoint?
    /// The places of the other points, to be hidden as little as can be.
    var others: [CGPoint] = []

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for view in subviews {
            let size = view.sizeThatFits(
                ProposedViewSize(
                    ReadoutPlace.room(in: bounds.size) { view.sizeThatFits(ProposedViewSize($0)) }))
            let frame = ReadoutPlace.frame(
                of: size, finger: finger, point: point, in: bounds.size, others: others)
            view.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: ProposedViewSize(size))
        }
    }
}

/// Where what is said of a point goes.
enum ReadoutPlace {
    /// How far it is kept from the view's edges.
    static let margin: CGFloat = 6
    /// How far from the middle of a finger is under it.
    static let finger: CGFloat = 30
    /// How far from the point is on it.
    static let point: CGFloat = 12

    /// How far a view beside a point no finger is on is from it: enough to see
    /// all of its dot.
    static let dot: CGFloat = 18

    /// How much of the view is left clear along one edge at the least, to be
    /// touched.
    static let clear: CGFloat = 44

    /// The room there is in a view of the size `pane` for what takes `size` of
    /// the room it is given.
    static func room(in pane: CGSize, for size: (CGSize) -> CGSize) -> CGSize {
        let whole = CGSize(width: pane.width - margin * 2, height: pane.height - margin * 2)
        let taken = size(whole)
        guard taken.width > pane.width - clear - margin, taken.height > pane.height - clear - margin else {
            return whole
        }
        return CGSize(width: whole.width, height: pane.height - clear - margin)
    }

    /// The frame, in a view of the size `pane`, of what is `size` big: above
    /// the finger or the point if there is room, as a hand is below it, else
    /// beside it, below it or in a corner. It is clear of the finger, then of
    /// the point, then of as many of `others` as can be, or as near to that as
    /// the view has room for.
    static func frame(
        of size: CGSize, finger touch: CGPoint?, point: CGPoint?, in pane: CGSize, others: [CGPoint] = []
    ) -> CGRect {
        let finger = touch ?? point ?? .zero
        let reach = touch == nil ? dot : Self.finger
        let fingertip = square(finger, reach)
        let mark = point.map { square($0, Self.point) }
        let (left, right) = (min(fingertip.minX, mark?.minX ?? .infinity), max(fingertip.maxX, mark?.maxX ?? 0))
        let level = finger.y - size.height / 2
        let far = CGPoint(x: pane.width, y: pane.height)
        let origins = [
            CGPoint(x: finger.x - size.width / 2, y: fingertip.minY - size.height),
            CGPoint(x: finger.x - size.width / 2, y: (mark ?? fingertip).minY - size.height),
            CGPoint(x: fingertip.maxX, y: level), CGPoint(x: fingertip.minX - size.width, y: level),
            CGPoint(x: right, y: level), CGPoint(x: left - size.width, y: level),
            CGPoint(x: finger.x - size.width / 2, y: fingertip.maxY),
            .zero, CGPoint(x: far.x, y: 0), CGPoint(x: 0, y: far.y), far,
        ]
        let frames = origins.map { origin in
            CGRect(
                origin: CGPoint(
                    x: max(min(origin.x, pane.width - margin - size.width), margin),
                    y: max(min(origin.y, pane.height - margin - size.height), margin)), size: size)
        }
        // How clear each is of the finger, then of the point, as far as it
        // need be, to a hundredth, and then how many others it hides.
        let merits = frames.map { frame in
            [
                (min(distance(from: frame, to: finger), reach) * 100).rounded(),
                (min(point.map { distance(from: frame, to: $0) } ?? Self.point, Self.point) * 100).rounded(),
                -CGFloat(others.count { distance(from: frame, to: $0) < Self.point }),
            ]
        }
        let best = merits.indices.dropFirst().reduce(0) {
            merits[$0].lexicographicallyPrecedes(merits[$1]) ? $1 : $0
        }
        return frames[best]
    }

    /// How far `point` is outside `frame`, or 0 inside it.
    static func distance(from frame: CGRect, to point: CGPoint) -> CGFloat {
        hypot(
            max(frame.minX - point.x, point.x - frame.maxX, 0), max(frame.minY - point.y, point.y - frame.maxY, 0))
    }

    private static func square(_ middle: CGPoint, _ reach: CGFloat) -> CGRect {
        CGRect(x: middle.x - reach, y: middle.y - reach, width: reach * 2, height: reach * 2)
    }
}
