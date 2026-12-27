import Editor
import EngineInterface
import ExpressionCore
import Keypad
import SwiftUI
import Worksheet

/// A line's answer, in the form it is shown in: maths drawn as the editor
/// draws a line, a list of maths with a comma after each item but the last,
/// or a number as text, with ≈ before a form that is approximate, or in
/// place of = in each solution that is rounded. A form too wide for its space
/// scrolls sideways.
/// Below it is where it holds, if that is not wherever it has a value, and then
/// what the line says beside it, its remark, if it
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
    var remark: EngineResult.Remark = []
    var condition: ConditionForm?
    var wholeNumber: Name?
    /// Whether the form is in amber. What is said beside it is not.
    var isAccent = false
    /// Whether what it was worked out from has moved on, so that the form is
    /// dimmed, as where it holds is. What is said beside it is quiet already and
    /// stays as it is.
    var isPassed = false
    /// How far outside itself it takes the tap that turns it.
    var reach = EdgeInsets()
    /// The answer's font size in points at the default text size.
    let pointSize: Double
    let turn: (() -> Void)?
    /// How far the reader's text size scales what is written as text: as far as
    /// `ExpressionView` scales maths.
    @ScaledMetric(relativeTo: .title2) private var textScale = 1.0
    @Environment(\.colorSchemeContrast) private var contrast

    /// How strong a dimmed form is: about as faint as amber can be on the edited
    /// line's card and still be read.
    nonisolated static func dimmed(isStrong: Bool) -> Double { isStrong ? 0.8 : 0.66 }

    var body: some View {
        if let form {
            if let turn {
                drawn(form)
                    .padding(reach)
                    .contentShape(Rectangle())
                    .onTapGesture(perform: turn)
                    .padding(-reach)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityHint(Text("Turns the result to its next form."))
                    .accessibilityAction { turn() }
            } else {
                drawn(form).allowsHitTesting(false)
            }
        } else if let sentence {
            Text(sentence).font(.callout).foregroundStyle(Quiet.words)
        }
    }

    /// The form, with its remark, if it has one.
    private func drawn(_ form: AnswerForm) -> some View {
        VStack(alignment: .trailing, spacing: pointSize / 8) {
            if remark.leads {
                Text(Self.text(remark, wholeNumber)).font(.callout).foregroundStyle(Quiet.words)
            }
            SidewaysScroll { _ in
                // The tap is the whole answer's, and this has the drag that scrolls.
                Group {
                    if isAccent { marked(form).foregroundStyle(KeypadView.amber) } else { marked(form) }
                }
                .allowsHitTesting(false)
            }
            .opacity(strength)
            if let condition { ConditionView(condition: condition).padding(.top, pointSize / 8).opacity(strength) }
            if !remark.isEmpty, !remark.leads {
                Text(Self.text(remark, wholeNumber)).font(.caption).foregroundStyle(Quiet.words)
                    .multilineTextAlignment(.trailing)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Result"))
        .accessibilityValue(
            Text(Self.spoken(form, remark: remark, condition: condition, wholeNumber: wholeNumber)))
    }

    private var strength: Double { isPassed ? Self.dimmed(isStrong: contrast == .increased) : 1 }

    /// The form, with its marks. Solutions stand on one baseline, as each
    /// rounded one is drawn in parts.
    private func marked(_ form: AnswerForm) -> some View {
        HStack(alignment: Self.marksEach(form) ? .firstTextBaseline : .center, spacing: pointSize / 4) {
            if Self.mark(form) != nil { approximately }
            switch form.content {
            case .maths(let tree): maths(tree)
            case .list(let trees): list(trees.count) { maths(trees[$0]) }
            case .solutions(let solutions): list(solutions.count) { solution(solutions[$0]) }
            case .text(let text): number(text)
            }
            if remark.leads { Text(".").font(.system(size: pointSize * textScale, design: .serif)) }
        }
    }

    /// `count` items, with what goes between them.
    private func list(_ count: Int, @ViewBuilder item: @escaping (Int) -> some View) -> some View {
        ForEach(0..<count, id: \.self) { index in
            item(index)
            if let mark = Self.separator(after: index, of: count, remark: remark) {
                Text(mark).font(.system(size: pointSize * textScale, design: .serif))
            }
        }
    }

    @ViewBuilder
    private func solution(_ solution: AnswerForm.Solution) -> some View {
        switch solution {
        case .exact(let tree): maths(tree)
        case .rounded(let name, let value):
            maths(name)
            approximately
            maths(value)
        }
    }

    /// ≈, as it is drawn before what is approximate.
    private var approximately: some View {
        Text(Self.approximate).font(.system(size: pointSize * textScale))
    }

    private func maths(_ tree: ExpressionTree) -> some View {
        ExpressionView(tree, pointSize: pointSize)
    }

    private func number(_ text: String) -> some View {
        Text(Self.typeset(text)).font(.system(size: pointSize * textScale, design: .serif))
    }

    /// A number as it is drawn, with a minus sign as maths has, in place of the
    /// hyphen it is copied and read with.
    nonisolated static func typeset(_ number: String) -> String {
        number.replacing("-", with: "\u{2212}")
    }

    nonisolated private static let approximate = "≈"

    /// Whether the form is solutions of which one is rounded, each with its
    /// own mark.
    nonisolated private static func marksEach(_ form: AnswerForm) -> Bool {
        if case .solutions = form.content { true } else { false }
    }

    /// The mark drawn before the form: ≈ when it is approximate, but for
    /// solutions, each of which has its own.
    nonisolated static func mark(_ form: AnswerForm) -> String? {
        if marksEach(form) { return nil }
        return form.isApproximate ? approximate : nil
    }

    /// What is drawn after the item at `index` of a list of `count`: a comma,
    /// "and" before the last item of a list that ends a sentence, and
    /// nothing after the last.
    nonisolated static func separator(after index: Int, of count: Int, remark: EngineResult.Remark) -> String? {
        if index == count - 1 { return nil }
        return remark.leads && index == count - 2 ? "and" : ","
    }

    /// The remark's text, with the letter the form shows any whole number
    /// by, or the first there is when the form has none.
    nonisolated static func text(_ remark: EngineResult.Remark, _ wholeNumber: Name?) -> String {
        remark.text(wholeNumber: wholeNumber ?? .wholeNumber(avoiding: []))
    }

    /// What VoiceOver reads: the form, after "approximately" when it is
    /// approximate, which each solution that is rounded says for itself, then
    /// where it holds, then its remark, or the remark first when it leads.
    nonisolated static func spoken(
        _ form: AnswerForm, remark: EngineResult.Remark = [], condition: ConditionForm? = nil, wholeNumber: Name? = nil
    ) -> String {
        let read =
            switch form.content {
            case .maths(let tree): tree.spokenForm()
            case .list(let trees): joined(trees.map { $0.spokenForm() }, remark: remark)
            case .solutions(let solutions): joined(solutions.map(spoken), remark: remark)
            case .text(let text): text
            }
        let value = mark(form) == nil ? read : "approximately " + read
        if remark.isEmpty, condition == nil { return value }
        let said = remark.isEmpty ? nil : text(remark, wholeNumber)
        let sentences =
            remark.leads
            ? [said.map { "\($0) \(value)." }, condition?.spokenForm] : [value + ".", condition?.spokenForm, said]
        return sentences.compactMap(\.self).joined(separator: " ")
    }

    /// "x equals 2", or "x approximately 1 point 4 1 4".
    nonisolated private static func spoken(_ solution: AnswerForm.Solution) -> String {
        switch solution {
        case .exact(let tree): tree.spokenForm()
        case .rounded(let name, let value): "\(name.spokenForm()) approximately \(value.spokenForm())"
        }
    }

    /// The items of a list as they are read, with what goes between them.
    nonisolated private static func joined(_ items: [String], remark: EngineResult.Remark) -> String {
        items.indices.map { index in
            let mark = separator(after: index, of: items.count, remark: remark)
            return items[index] + (mark.map { $0 == "," ? ", " : " \($0) " } ?? "")
        }.joined()
    }
}
