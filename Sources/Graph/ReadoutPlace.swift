import SwiftUI

/// Puts one view beside a finger, or a point no finger is on, inside the view
/// it is in.
struct BesideFinger: Layout {
    let finger: CGPoint?
    let point: CGPoint?
    /// The places of the other points, to be hidden as little as can be.
    var others: [CGPoint] = []
    /// Whether the view is given less room where it would otherwise be on the point or
    /// on another, for one that can be lower or narrower, as `ReadoutPlace.frame(of:)`
    /// has it.
    var givesWay = false

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for view in subviews {
            let size = { (room: CGSize) in view.sizeThatFits(ProposedViewSize(room)) }
            let spot = ReadoutPlace.Spot(finger: finger, point: point, pane: bounds.size, others: others)
            let frame =
                givesWay ? spot.frame(of: size) : spot.frame(of: size(ReadoutPlace.room(in: bounds.size, for: size)))
            view.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                proposal: ProposedViewSize(frame.size))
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

    /// The frame, in a view of the size `pane`, of what is `size` big
    /// (`Spot.frame(of:)`).
    static func frame(
        of size: CGSize, finger: CGPoint?, point: CGPoint?, in pane: CGSize, others: [CGPoint] = []
    ) -> CGRect {
        Spot(finger: finger, point: point, pane: pane, others: others).frame(of: size)
    }

    /// How far `point` is outside `frame`, or 0 inside it.
    static func distance(from frame: CGRect, to point: CGPoint) -> CGFloat {
        hypot(
            max(frame.minX - point.x, point.x - frame.maxX, 0), max(frame.minY - point.y, point.y - frame.maxY, 0))
    }

    static func square(_ middle: CGPoint, _ reach: CGFloat) -> CGRect {
        CGRect(x: middle.x - reach, y: middle.y - reach, width: reach * 2, height: reach * 2)
    }
}
