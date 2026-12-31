import EngineInterface
import SwiftUI

/// The dot of a marked point. Its shape says what it is without its colour: a
/// disc for a root, a ring for a point that turns and is no root, and a square
/// on its corner where two curves meet. Its edge is the ground's colour, which
/// parts it from the curve.
struct PointDot {
    enum Shape { case disc, ring, square }

    /// How wide a dot is, in points, within its edge.
    static let width: CGFloat = 12
    static let edge: CGFloat = 2

    let shape: Shape

    init(_ kinds: Set<CurvePoint.Kind>) {
        shape = kinds.contains(.intersection) ? .square : kinds.contains(.root) ? .disc : .ring
    }

    /// Draws the dot in `color`, the curve's, but for a meeting's, which is of
    /// no one curve and is white. One selected is larger.
    func draw(in context: GraphicsContext, at place: CGPoint, color: Color, isSelected: Bool) {
        let side = Self.width * (isSelected ? 1.4 : 1)
        let outline = path(at: place, side: side)
        context.stroke(outline, with: .color(GraphColors.ground), lineWidth: Self.edge * 2)
        switch shape {
        case .disc: context.fill(outline, with: .color(color))
        case .square: context.fill(outline, with: .color(.white))
        case .ring:
            context.fill(outline, with: .color(color))
            context.fill(path(at: place, side: side / 2), with: .color(GraphColors.ground))
        }
    }

    /// Whether the dot at `place`, or the edge it has, is over any of the text in
    /// `frame`. A sixth of a line is clear above its numbers, and as much below.
    func covers(_ frame: CGRect, at place: CGPoint, isSelected: Bool) -> Bool {
        let text = frame.insetBy(dx: 0, dy: frame.height / 6)
        let across = max(text.minX - place.x, 0, place.x - text.maxX)
        let down = max(text.minY - place.y, 0, place.y - text.maxY)
        let half = Self.width / 2 * (isSelected ? 1.4 : 1)
        return shape == .square
            ? across + down < half * 1.2 + Self.edge * 2.squareRoot() : hypot(across, down) < half + Self.edge
    }

    private func path(at place: CGPoint, side: CGFloat) -> Path {
        let half = side / 2
        guard shape == .square else {
            return Path(ellipseIn: CGRect(x: place.x - half, y: place.y - half, width: side, height: side))
        }
        // As far across, corner to corner, as a disc looks the size of.
        let reach = half * 1.2
        return Path { path in
            path.move(to: CGPoint(x: place.x, y: place.y - reach))
            path.addLine(to: CGPoint(x: place.x + reach, y: place.y))
            path.addLine(to: CGPoint(x: place.x, y: place.y + reach))
            path.addLine(to: CGPoint(x: place.x - reach, y: place.y))
            path.closeSubpath()
        }
    }
}
