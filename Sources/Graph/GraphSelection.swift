import SwiftUI

/// Which of the graph's points is selected, and which is under a finger.
extension GraphModel {
    /// The point selected, as it is now, or `nil`.
    public var selected: GraphPoint? { points.first { $0.id == selection } }

    /// Selects one of `points`.
    public func select(_ id: GraphPoint.ID) { selection = id }

    /// Selects none.
    public func clearSelection() { selection = nil }

    /// Where the point is in the view, for its dot and to put its label by;
    /// `nil` before the view has a size, and for one outside the window.
    public func position(of point: GraphPoint) -> CGPoint? {
        guard let size, window.across.contains(point.place.across), window.upward.contains(point.place.height) else {
            return nil
        }
        let projection = Projection(window: window, size: size)
        return CGPoint(
            x: projection.across(point.place.across) * size.width,
            y: projection.down(point.place.height) * size.height)
    }

    /// The point nearest `place` in the view, no further than `reach` points
    /// from it: of every curve for a tap, and of the one `curve` for a trace.
    public func point(near place: CGPoint, within reach: CGFloat = 22, on curve: Int? = nil) -> GraphPoint? {
        points.filter { curve.map($0.curves.contains) ?? true }
            .compactMap { point in position(of: point).map { (point, hypot($0.x - place.x, $0.y - place.y)) } }
            .filter { $0.1 <= reach }
            .min { $0.1 < $1.1 }?.0
    }
}
