import Keypad
import SwiftUI

/// The graph's frame: a thin line with rounded corners, in from the edges of
/// its space, which nothing the graph draws goes past.
struct GraphFrame: ViewModifier {
    /// The space around the frame.
    static let margin = 8.0

    @Environment(\.colorSchemeContrast) private var contrast

    /// Its line's colour, whole with Increase Contrast.
    nonisolated static func color(isStrong: Bool) -> Color { KeypadView.amber.opacity(isStrong ? 1 : 0.5) }

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 12)
        content
            .clipShape(shape)
            .overlay { shape.strokeBorder(Self.color(isStrong: contrast == .increased)).allowsHitTesting(false) }
            .padding(Self.margin)
    }
}
