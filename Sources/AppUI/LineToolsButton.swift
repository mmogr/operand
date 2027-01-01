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
    nonisolated static let touch = 44.0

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

    /// How far from halfway down a row `height` points tall the button is, for all of
    /// its touch to be in the part of the row that is in `space`, which is in points
    /// from the row's top. Halfway down a line taller than the lines' space is off the
    /// screen while its last rows are typed, so the button stops at the edge, and goes
    /// no further than the row does.
    nonisolated static func shift(inRow height: Double, within space: ClosedRange<Double>) -> Double {
        let (middle, half) = (height / 2, min(touch, height) / 2)
        let inView = min(max(middle, space.lowerBound + touch / 2), space.upperBound - touch / 2)
        return min(max(inView, half), height - half) - middle
    }

    /// How wide the circle is beside maths `pointSize` points tall, as the
    /// reader's text size scales it.
    static func width(pointSize: Double) -> Double { min(touch, pointSize * 1.1) }
}

extension View {
    /// Puts the button at the end of a row, halfway down it or as near to that as is in
    /// view (`LineToolsButton.shift`). It moves with the lines as they scroll, and
    /// takes no room.
    func toolsButton(_ button: LineToolsButton?) -> some View {
        overlay(alignment: .trailing) {
            button.frame(maxHeight: .infinity).visualEffect { button, row in
                let space = row.bounds(of: .named(BesideLine.Space.lines))
                return button.offset(
                    y: space.map { LineToolsButton.shift(inRow: row.size.height, within: $0.minY...$0.maxY) } ?? 0)
            }
        }
    }
}
