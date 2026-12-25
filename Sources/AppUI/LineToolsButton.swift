import Keypad
import SwiftUI

/// The button at the end of the edited line, which opens the bubble of tools
/// beside it: a small amber chevron in a circle, no taller than the line's row,
/// that takes a touch 44 points across. Its room is kept while it `isOffered`
/// and while it is not, so the line stays as it is as the button goes and comes.
struct LineToolsButton: View {
    let isOffered: Bool
    /// How wide its circle is, which `width(pointSize:)` gives.
    let width: Double
    let action: () -> Void

    static let name = "Tools for this line"
    /// The space between it and what is before it.
    static let gap = 8.0
    private static let touch = 44.0

    var body: some View {
        ZStack {
            Color.clear
            if isOffered {
                Button(action: action) {
                    Image(systemName: "chevron.down")
                        .font(.system(size: width * 0.42, weight: .bold))
                        .foregroundStyle(KeypadView.amber)
                        .frame(width: width, height: width)
                        .background(Circle().fill(KeypadView.amber.opacity(0.22)))
                        .frame(width: Self.touch, height: Self.touch)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(Self.name))
                .accessibilityHint(Text("Shows what can be done with it."))
            }
        }
        .frame(width: width, height: width)
    }

    /// How wide the circle is beside maths `pointSize` points tall, as the
    /// reader's text size scales it.
    static func width(pointSize: Double) -> Double { min(touch, pointSize * 1.1) }
}
