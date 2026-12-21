import Editor
import SwiftUI
import Worksheet

/// A line's answer, in the form it is shown in: maths drawn as the editor
/// draws a line, or a number as text, with ≈ before a form that is
/// approximate. A tap on it sends `turn`, which turns it to its next form.
/// With no form it shows the line's sentence, if it has one.
struct AnswerView: View {
    let form: AnswerForm?
    let sentence: String?
    let pointSize: Double
    let turn: () -> Void

    var body: some View {
        if let form {
            HStack(alignment: .center, spacing: pointSize / 4) {
                if let mark = Self.mark(form) { Text(mark).font(.system(size: pointSize)) }
                switch form.content {
                case .maths(let tree): ExpressionView(tree, pointSize: pointSize) { _ in turn() }
                case .text(let text):
                    Text(text).font(.system(size: pointSize, design: .serif)).onTapGesture(perform: turn)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Result"))
            .accessibilityValue(Text(Self.spoken(form)))
            .accessibilityAddTraits(.isButton)
            .accessibilityHint(Text("Turns the result to its next form."))
            .accessibilityAction { turn() }
        } else if let sentence {
            Text(sentence).font(.callout).foregroundStyle(.secondary)
        }
    }

    /// The mark drawn before the form: ≈ when it is approximate.
    nonisolated static func mark(_ form: AnswerForm) -> String? {
        form.isApproximate ? "≈" : nil
    }

    /// What VoiceOver reads: the form, after "approximately" when it is
    /// approximate.
    nonisolated static func spoken(_ form: AnswerForm) -> String {
        let read =
            switch form.content {
            case .maths(let tree): tree.spokenForm()
            case .text(let text): text
            }
        return form.isApproximate ? "approximately " + read : read
    }
}
