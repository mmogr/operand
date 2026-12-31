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
        show(Self.starting(for: isSampled ? drawn.keys.sorted().compactMap { drawn[$0]?.curve } : [], in: size))
    }
}
