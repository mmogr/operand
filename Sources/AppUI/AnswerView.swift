import Editor
import EngineInterface
import ExpressionCore
import SwiftUI
import Worksheet

/// A line's answer, in the form it is shown in: maths drawn as the editor
/// draws a line, a list of maths with a comma after each item but the last,
/// or a number as text, with ≈ before a form that is
/// approximate. A form too wide for its space scrolls sideways.
/// Below it is what the line says beside it, its remark, if it
/// has one; a remark that leads is above it instead, and the form ends its
/// sentence, as "Every number except x = −1 and x = 1." does. A remark on a
/// family of solutions names the letter the form shows any whole number by,
/// `wholeNumber`. A tap on it
/// sends `turn`, which turns it to its next form; with no `turn`, as in an
/// example, it is not a button. With no form it shows the line's sentence,
/// if it has one.
struct AnswerView: View {
    let form: AnswerForm?
    let sentence: String?
    var remark: EngineResult.Remark?
    var wholeNumber: Name?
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
            if let remark, remark.leads {
                Text(Self.text(remark, wholeNumber)).font(.callout).foregroundStyle(.secondary)
            }
            SidewaysScroll { _ in marked(form, turn) }
            if let remark, !remark.leads {
                Text(Self.text(remark, wholeNumber)).font(.caption).foregroundStyle(.secondary)
                    .multilineTextAlignment(.trailing)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Result"))
        .accessibilityValue(Text(Self.spoken(form, remark: remark, wholeNumber: wholeNumber)))
    }

    /// The form, with its mark.
    private func marked(_ form: AnswerForm, _ turn: @escaping () -> Void) -> some View {
        HStack(alignment: .center, spacing: pointSize / 4) {
            if let mark = Self.mark(form) { Text(mark).font(.system(size: pointSize)) }
            switch form.content {
            case .maths(let tree): ExpressionView(tree, pointSize: pointSize, onTap: { _ in turn() })
            case .list(let trees):
                ForEach(trees.indices, id: \.self) { index in
                    ExpressionView(trees[index], pointSize: pointSize, onTap: { _ in turn() })
                    if let mark = Self.separator(after: index, of: trees.count, remark: remark) {
                        Text(mark).font(.system(size: pointSize, design: .serif))
                    }
                }
            case .text(let text):
                Text(text).font(.system(size: pointSize, design: .serif)).onTapGesture(perform: turn)
            }
            if remark?.leads == true { Text(".").font(.system(size: pointSize, design: .serif)) }
        }
    }

    /// The mark drawn before the form: ≈ when it is approximate.
    nonisolated static func mark(_ form: AnswerForm) -> String? {
        form.isApproximate ? "≈" : nil
    }

    /// What is drawn after the item at `index` of a list of `count`: a comma,
    /// "and" before the last item of a list that ends a sentence, and
    /// nothing after the last.
    nonisolated static func separator(after index: Int, of count: Int, remark: EngineResult.Remark?) -> String? {
        if index == count - 1 { return nil }
        return remark?.leads == true && index == count - 2 ? "and" : ","
    }

    /// The remark's text, with the letter the form shows any whole number
    /// by, or the first there is when the form has none.
    nonisolated static func text(_ remark: EngineResult.Remark, _ wholeNumber: Name?) -> String {
        remark.text(wholeNumber: wholeNumber ?? .wholeNumber(avoiding: []))
    }

    /// What VoiceOver reads: the form, after "approximately" when it is
    /// approximate, then its remark, or the remark first when it leads.
    nonisolated static func spoken(
        _ form: AnswerForm, remark: EngineResult.Remark? = nil, wholeNumber: Name? = nil
    ) -> String {
        let read =
            switch form.content {
            case .maths(let tree): tree.spokenForm()
            case .list(let trees):
                trees.indices.map { index in
                    let mark = separator(after: index, of: trees.count, remark: remark)
                    return trees[index].spokenForm() + (mark.map { $0 == "," ? ", " : " \($0) " } ?? "")
                }.joined()
            case .text(let text): text
            }
        let value = form.isApproximate ? "approximately " + read : read
        guard let remark else { return value }
        let said = text(remark, wholeNumber)
        return remark.leads ? "\(said) \(value)." : "\(value). \(said)"
    }
}
