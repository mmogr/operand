import Editor
import Keypad
import SwiftUI
import Worksheet

/// The app's first screen: the line the keypad edits, with its caret and
/// any selection, and beneath it the lines its badges made, each with its
/// answer on the right, above the keypad. With a selection the context row
/// shows the operations offered on it as badges, then its path as chips;
/// with none, the suggestions for the empty slot the cursor is in. Keys,
/// taps, chips and badges go to `Session`, which holds the state and sends
/// every rule to the model; this view only draws it. A first composition,
/// which the worksheet's own view replaces.
public struct FirstLineView: View {
    @State private var session: Session

    /// The screen over the engine this build has.
    public init() {
        self.init(session: Session(engine: AbsentEngine()))
    }

    init(session: Session) {
        _session = State(initialValue: session)
    }

    public var body: some View {
        GeometryReader { space in
            let size = Self.lineSize(width: space.size.width)
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: size / 2) {
                        ForEach(session.lines, id: \.id) { line in row(line, size: size) }
                    }
                    .padding()
                }
                .defaultScrollAnchor(.bottom)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                KeypadView(page: session.editor.page, isEnabled: Line.carriesOut, context: context) {
                    session.press($0)
                }
                .frame(height: space.size.height * Self.keypadShare)
            }
        }
        .background(KeypadView.graphite)
        .foregroundStyle(.white)
    }

    /// One line: its expression, the edited one with its caret and
    /// selection, a line a badge made set in by one em, and its answer on
    /// the right.
    private func row(_ line: Worksheet::Line, size: Double) -> some View {
        HStack(alignment: .center) {
            if line.id == session.editing {
                ExpressionView(
                    session.editor.tree, cursor: session.editor.cursor, selection: session.editor.selection,
                    pointSize: size
                ) { session.tap($0) }
            } else {
                ExpressionView(line.expression, pointSize: size)
            }
            Spacer(minLength: size)
            AnswerView(form: session.shown.form(of: line), sentence: line.state.sentence, pointSize: size) {
                session.turn(line)
            }
        }
        .padding(.leading, line.origin == nil ? 0 : size)
    }

    /// The context row: the badges and the path of the selection, or with
    /// nothing selected the suggestions for the cursor's slot, which the
    /// editor gives only then.
    private var context: AnyView {
        if session.editor.selection == nil {
            AnyView(SuggestionChips(suggestions: session.editor.suggestions) { session.choose($0) })
        } else {
            AnyView(
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        BadgeChips(offers: session.offers) { session.run($0) }
                        PathChips(
                            levels: session.editor.path, selected: session.editor.selection
                        ) { session.select($0) }
                    }
                })
        }
    }

    /// The part of the height the keypad takes; the lines have the rest.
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
