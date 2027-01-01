import ExpressionCore
import Keypad
import SwiftUI
import Worksheet

/// What can be typed, and Help, over the one line of a worksheet with nothing in
/// it: they go at the first key, and come back with an empty worksheet. The lines
/// are at the foot of their list, over the keypad, so what is over them comes and
/// goes with none moved. VoiceOver reads the line first. They are on one row where
/// they fit.
struct StartingWords: View {
    let showHelp: () -> Void

    /// Whether they are said of `worksheet`: with nothing in it, as when it has just
    /// been cleared, and with the keypad there to type on.
    static func areSaid(of worksheet: Worksheet, in layout: ScreenLayout) -> Bool {
        layout.showsKeypad && !worksheet.canClear
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                words
                Spacer(minLength: Self.gap)
                help
            }
            VStack(alignment: .leading, spacing: 0) {
                words
                help
            }
        }
        .font(SaidOfALine.font)
        // As far in as the maths of the line above.
        .padding(.horizontal, LineGround.margin + LineGround.inset)
        // An iPhone goes by the priority, and a Mac, in the tests, by what is drawn last.
        .accessibilityElement(children: .contain)
        .accessibilitySortPriority(-1)
        .zIndex(2)
    }

    private var words: some View { Text(Said.whatToType).foregroundStyle(Quiet.words) }

    private var help: some View {
        Button(action: showHelp) {
            Text(HelpScreen.title)
                .foregroundStyle(KeypadView.amber)
                .frame(minWidth: Self.least, minHeight: Self.least, alignment: .trailing)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// The least that a touch is given, across and down.
    private static let least = 44.0

    private static let gap = 12.0
}
