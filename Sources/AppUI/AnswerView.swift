import Editor
import SwiftUI
import Worksheet

/// A line's answer, in the form it is shown in: maths drawn as the editor
/// draws a line, a list of maths with a comma after each item but the last,
/// or a number as text, with ≈ before a form that is
/// approximate. Below it is what the line says beside it, its remark, if it
/// has one. A tap on it sends `turn`, which turns it to its next form;
/// with no `turn`, as in an example, it is not a button.
/// With no form it shows the line's sentence, if it has one.
struct AnswerView: View {
    let form: AnswerForm?
    let sentence: String?
    var remark: String?
    let pointSize: Double
    let turn: (() -> Void)?

    var body: some View {
        if let form {
            if let turn {
                drawn(form, turn)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityHint(Text("Turns the result to its next form."))
                    .accessibilityAction { turn() }
            } else {
                drawn(form) {}.allowsHitTesting(false)
            }
        } else if let sentence {
            Text(sentence).font(.callout).foregroundStyle(.secondary)
        }
    }

    /// The form, with its remark, if it has one.
    private func drawn(_ form: AnswerForm, _ turn: @escaping () -> Void) -> some View {
        VStack(alignment: .trailing, spacing: pointSize / 8) {
            marked(form, turn)
            if let remark {
                Text(remark).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.trailing)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Result"))
        .accessibilityValue(Text(Self.spoken(form, remark: remark)))
    }

    /// The form, with its mark.
    private func marked(_ form: AnswerForm, _ turn: @escaping () -> Void) -> some View {
        HStack(alignment: .center, spacing: pointSize / 4) {
            if let mark = Self.mark(form) { Text(mark).font(.system(size: pointSize)) }
            switch form.content {
            case .maths(let tree): ExpressionView(tree, pointSize: pointSize) { _ in turn() }
            case .list(let trees):
                ForEach(trees.indices, id: \.self) { index in
                    ExpressionView(trees[index], pointSize: pointSize) { _ in turn() }
                    if index < trees.count - 1 { Text(",").font(.system(size: pointSize, design: .serif)) }
                }
            case .text(let text):
                Text(text).font(.system(size: pointSize, design: .serif)).onTapGesture(perform: turn)
            }
        }
    }

    /// The mark drawn before the form: ≈ when it is approximate.
    nonisolated static func mark(_ form: AnswerForm) -> String? {
        form.isApproximate ? "≈" : nil
    }

    /// What VoiceOver reads: the form, after "approximately" when it is
    /// approximate, then its remark.
    nonisolated static func spoken(_ form: AnswerForm, remark: String? = nil) -> String {
        let read =
            switch form.content {
            case .maths(let tree): tree.spokenForm()
            case .list(let trees): trees.map { $0.spokenForm() }.joined(separator: ", ")
            case .text(let text): text
            }
        return (form.isApproximate ? "approximately " + read : read) + (remark.map { ". " + $0 } ?? "")
    }
}
