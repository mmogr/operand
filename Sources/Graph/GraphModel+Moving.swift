import Plotting
import SwiftUI

/// What a gesture does to the window.
extension GraphModel {
    /// Moves what is shown by `translation` points, as a finger does.
    func pan(by translation: CGSize) {
        guard let size else { return }
        let (across, upward) = Projection(window: window, size: size).lengths(of: translation)
        start = .left
        show(window.panned(across: -across, upward: upward))
    }

    /// How far a finger moves before the system takes it for a drag, in points.
    static let slack = 10.0

    /// Moves what is shown as a drag begins, by what the finger has moved since it
    /// went down, `moved`, past the `slack`. That is a few points as a rule, and all of
    /// the drag where the app is told of it once it is over.
    func beginPan(by moved: CGSize) {
        let length = hypot(moved.width, moved.height)
        guard length > Self.slack else { return }
        let past = 1 - Self.slack / length
        pan(by: CGSize(width: moved.width * past, height: moved.height * past))
    }

    /// Scales what is shown by `factor` about the place at `point`, which
    /// stays where it is.
    func zoom(by factor: Double, about point: CGPoint) {
        guard let size else { return }
        let fixed = Projection(window: window, size: size).place(at: point)
        start = .left
        show(window.zoomed(across: factor, upward: factor, about: fixed))
    }

    /// Scales what is shown by `factor` about its middle.
    func zoom(by factor: Double) {
        guard let size else { return }
        zoom(by: factor, about: CGPoint(x: size.width / 2, y: size.height / 2))
    }

    /// Shows the starting window. Where the samples there are do not reach the
    /// middle of it, it is found once those for it do.
    func restore() {
        guard let size else { return }
        let isSampled = drawn.values.allSatisfy { $0.request.window.isWorthDrawing(in: Self.square) }
        start = isSampled ? .shown(size) : .opening
        let rows = Set(systems.flatMap(\.curves))
        let crossings = points.filter { !rows.isDisjoint(with: $0.curves) }.map(\.place)
        let curves = isSampled ? drawn.keys.sorted().compactMap { drawn[$0]?.curve } : []
        show(Self.starting(for: curves, crossing: crossings, in: size))
    }
}
