import Plotting
import SwiftUI

extension GraphModel {
    /// Ten each way from the origin, which a view's shape then makes taller
    /// or shorter.
    static let square: PlotWindow = {
        guard let window = PlotWindow(across: -10...10, upward: -10...10) else {
            preconditionFailure("The window ten each way is one")
        }
        return window
    }()

    /// `window`, of a view of the size `old`, as one of the size `size` shows it.
    static func fitted(_ window: PlotWindow, from old: CGSize, to size: CGSize) -> PlotWindow {
        let middle = Projection(window: window, size: size).place(at: CGPoint(x: size.width / 2, y: size.height / 2))
        return window.zoomed(
            across: 1, upward: old.height / old.width * (size.width / size.height), about: middle)
    }
}
