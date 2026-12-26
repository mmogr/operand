import Plotting
import SwiftUI

extension Projection {
    /// Slanting lines across the view, one through each crossing of the grid's
    /// lines and three between each two along it. Each is at one place of the
    /// graph however the window is moved, and as it is zoomed until the grid takes
    /// another step, so they go with the curves under a finger and do not swim.
    func hatching() -> Path {
        let across = AxisSteps(over: window.across, length: size.width, spacing: Self.leastStep) { _ in 0 }.marks
        let upward = AxisSteps(over: window.upward, length: size.height, spacing: Self.leastStep) { _ in 0 }.marks
        guard across.count > 1, upward.count > 1 else { return Path() }
        let columns = across.prefix(2).map { self.across($0.value) * size.width }
        let rows = upward.prefix(2).map { down($0.value) * size.height }
        let (gap, slant) = ((columns[1] - columns[0]) / 4, (columns[1] - columns[0]) / (rows[0] - rows[1]))
        // How far along the first of the grid's rows they begin and end.
        let (left, right) = (-rows[0] * slant, size.width + (size.height - rows[0]) * slant)
        guard gap > 1, slant > 0 else { return Path() }
        var path = Path()
        for index in Int(((left - columns[0]) / gap).rounded(.down))...Int(((right - columns[0]) / gap).rounded(.up)) {
            let start = columns[0] + Double(index) * gap
            path.move(to: CGPoint(x: start - (size.height - rows[0]) * slant, y: size.height))
            path.addLine(to: CGPoint(x: start + rows[0] * slant, y: 0))
        }
        return path
    }

    /// The least space between the lines of the grid they are laid on, in points.
    private static let leastStep = 36.0
}
