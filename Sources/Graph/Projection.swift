import Plotting
import SwiftUI

/// Where a window's places are in a view of a size, in points from its top
/// left corner. The size is not empty.
struct Projection {
    let window: PlotWindow
    let size: CGSize

    private var width: Double { window.across.upperBound - window.across.lowerBound }
    private var height: Double { window.upward.upperBound - window.upward.lowerBound }

    /// How far across the view x is, as a part of its width, and how far
    /// down y is, as a part of its height. Each is held within a thousand
    /// million views, so it is finite whatever the curve's height, and a
    /// line drawn to it crosses the view where it would have.
    func across(_ value: Double) -> Double { Self.held((value - window.across.lowerBound) / width) }
    func down(_ value: Double) -> Double { Self.held((window.upward.upperBound - value) / height) }

    private static func held(_ part: Double) -> Double { min(max(part, -1e9), 1e9) }

    /// Where a place is in the view, or outside it.
    func place(of place: Curve.Point) -> CGPoint {
        CGPoint(x: across(place.across) * size.width, y: down(place.height) * size.height)
    }

    /// The place at a point of the view.
    func place(at point: CGPoint) -> Curve.Point {
        Curve.Point(
            across: window.across.lowerBound + point.x / size.width * width,
            height: window.upward.upperBound - point.y / size.height * height)
    }

    /// A distance in points as lengths of x and of y, y counted downward.
    func lengths(of distance: CGSize) -> (across: Double, down: Double) {
        (distance.width / size.width * width, distance.height / size.height * height)
    }

    /// A curve's runs as a path, each cut to what lies in the view or a little
    /// outside it, so every point of the path is near the view.
    func path(of runs: [[Curve.Point]]) -> Path {
        var path = Path()
        for run in runs {
            let points = run.map { (across: across($0.across), down: down($0.height)) }
            var isJoined = false
            for (start, end) in zip(points, points.dropFirst()) {
                guard let part = Self.inView(from: start, to: end) else {
                    isJoined = false
                    continue
                }
                func point(_ along: Double) -> CGPoint {
                    CGPoint(
                        x: (start.across + (end.across - start.across) * along) * size.width,
                        y: (start.down + (end.down - start.down) * along) * size.height)
                }
                if !isJoined || part.lowerBound > 0 { path.move(to: point(part.lowerBound)) }
                path.addLine(to: point(part.upperBound))
                isJoined = part.upperBound == 1
            }
        }
        return path
    }

    /// The part of a line inside the view and a twentieth of it round about,
    /// from 0 at its start to 1 at its end, or `nil` when it is all outside.
    private static func inView(
        from start: (across: Double, down: Double), to end: (across: Double, down: Double)
    ) -> ClosedRange<Double>? {
        var (first, last) = (0.0, 1.0)
        for (near, far) in [(start.across, end.across), (start.down, end.down)] {
            if near == far {
                guard near >= -0.05, near <= 1.05 else { return nil }
                continue
            }
            let edges = [(-0.05 - near) / (far - near), (1.05 - near) / (far - near)]
            first = max(first, min(edges[0], edges[1]))
            last = min(last, max(edges[0], edges[1]))
        }
        return first <= last ? first...last : nil
    }
}
