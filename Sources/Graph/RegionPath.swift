import Plotting
import SwiftUI

extension Projection {
    /// Outlines as one path to be filled, each cut to the view and a twentieth
    /// of it round about, so every point of the path is near the view however
    /// far it is zoomed in. What an outline has outside is drawn along the edge
    /// of that, which the view does not show.
    func path(filling outlines: [[Curve.Point]]) -> Path {
        var path = Path()
        for outline in outlines {
            var points = outline.map { Part(across: across($0.across), down: down($0.height)) }
            for side in [Side.left, .right, .top, .bottom] { points = side.cut(points) }
            guard points.count > 2 else { continue }
            path.addLines(points.map { CGPoint(x: $0.across * size.width, y: $0.down * size.height) })
            path.closeSubpath()
        }
        return path
    }

    /// A place, as parts of the view's width and height.
    private struct Part {
        let across: Double
        let down: Double
    }

    private enum Side {
        case left, right, top, bottom

        /// How far inside this side `part` is, below 0 outside.
        private func depth(_ part: Part) -> Double {
            switch self {
            case .left: part.across + 0.05
            case .right: 1.05 - part.across
            case .top: part.down + 0.05
            case .bottom: 1.05 - part.down
            }
        }

        /// What of a closed outline is inside this side.
        func cut(_ outline: [Part]) -> [Part] {
            guard var last = outline.last else { return [] }
            var kept: [Part] = []
            for part in outline {
                let (before, after) = (depth(last), depth(part))
                if (before < 0) != (after < 0) {
                    let along = before / (before - after)
                    kept.append(
                        Part(
                            across: last.across + (part.across - last.across) * along,
                            down: last.down + (part.down - last.down) * along))
                }
                if after >= 0 { kept.append(part) }
                last = part
            }
            return kept
        }
    }
}
