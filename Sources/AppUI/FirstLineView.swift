import Editor
import Keypad
import SwiftUI

/// The app's first screen: one line of maths, with its caret and any
/// selection, above the keypad, whose context row shows the selection's
/// path as chips, or with nothing selected the suggestions for the empty
/// slot the cursor is in. Keys, taps and chips go to `Line`, which holds the
/// state and every rule; this view only draws it. A first composition to
/// try the editor and the keypad together, not the worksheet or the app's
/// layout, which replace it.
public struct FirstLineView: View {
    @State private var line = Line()

    public init() {}

    public var body: some View {
        GeometryReader { space in
            VStack(spacing: 0) {
                ExpressionView(
                    line.tree, cursor: line.cursor, selection: line.selection,
                    pointSize: Self.lineSize(width: space.size.width)
                ) { line.tap($0) }
                .padding()
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                KeypadView(page: line.page, isEnabled: Line.carriesOut, context: context) { line.press($0) }
                    .frame(height: space.size.height * Self.keypadShare)
            }
        }
        .background(KeypadView.graphite)
        .foregroundStyle(.white)
    }

    /// The context row: the selection's path, or with nothing selected the
    /// suggestions for the cursor's slot, which `Line` gives only then.
    private var context: AnyView {
        if line.selection == nil {
            AnyView(SuggestionChips(suggestions: line.suggestions) { line.choose($0) })
        } else {
            AnyView(PathChips(levels: line.path, selected: line.selection) { line.select($0) })
        }
    }

    /// The part of the height the keypad takes; the line has the rest. A
    /// line wider than the screen runs off its right edge: scrolling it is
    /// the worksheet's.
    static let keypadShare = 0.62

    /// The line's font size in points for `width` points across: a
    /// fourteenth of the width, so a line of some twenty characters fits,
    /// and from 22 points, a little above the body text, to 44, the size of
    /// a large title twice over, so a wide screen does not make it huge.
    static func lineSize(width: Double) -> Double {
        min(max(width / 14, 22), 44)
    }
}

#Preview {
    FirstLineView()
}
