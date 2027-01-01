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
/// scrolls sideways, but a list is then on rows, an item to each, with how many
/// there are above them, as the last can be out of sight; and an item too wide by
/// itself scrolls.
/// Below it is where it holds, if that is not wherever it has a value, and then
/// what the line says beside it, its remark, if it
/// has one; a remark that leads is above it instead, and the form ends its
/// sentence, as "Every number except x = −1 and x = 1." does. A remark on a
/// family of solutions names the letter the form shows any whole number by,
/// `wholeNumber`. A tap on it
/// sends `turn`, which turns it to its next form; with no `turn`, as in an
/// example, it is not a button. With no form it shows the line's sentence,
/// if it has one. A form of cases is `CasesView`'s, which says of each where it holds
/// and what is beside it.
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
    /// What is drawn in place of the form where that is wider than its space, if
    /// anything is.
    var instead: Instead?
    /// Whether one that a tap does not turn takes a drag along it, where it is wider
    /// than its space. In a row that is a button it is the row that has the touch.
    var isScrolled = false
    /// What opens the cases of the form that are not shown at first.
    var others: CasesView.Others?
    /// How far outside itself it takes the tap that turns it.
    var reach = EdgeInsets()
    /// The answer's font size in points at the default text size.
    let pointSize: Double
    let turn: (() -> Void)?
    /// How far the reader's text size scales what is written as text.
    @TextScale private var textScale
    @Environment(\.colorSchemeContrast) private var contrast

    /// How strong a dimmed form is: about as faint as amber can be on the edited
    /// line's card and still be read.
    nonisolated static func dimmed(isStrong: Bool) -> Double { isStrong ? 0.8 : 0.66 }

    /// What takes the place of a form too wide for its space, the form itself while
    /// there is no other, and what is told whether it has.
    struct Instead {
        let form: AnswerForm?
        let isShown: (Bool) -> Void
    }

    var body: some View {
        if let form {
            if case .cases(let cases) = form.content {
                CasesView(
                    form: cases, isAccent: isAccent, strength: strength, others: others, pointSize: pointSize,
                    turn: turn
                )
                .contentShape(Rectangle())
                .onTapGesture { turn?() }
                .allowsHitTesting(turn != nil)
            } else if let turn {
                drawn(form)
                    .padding(reach)
                    .contentShape(Rectangle())
                    .onTapGesture(perform: turn)
                    .padding(-reach)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityHint(Text("Turns the result to its next form."))
                    .accessibilityAction { turn() }
            } else {
                drawn(form).allowsHitTesting(isScrolled)
            }
        } else if let sentence {
            SaidOfALine(sentence)
        }
    }

    /// The form, with its remark, if it has one.
    private func drawn(_ form: AnswerForm) -> some View {
        VStack(alignment: .trailing, spacing: pointSize / 8) {
            if remark.leads {
                SaidOfALine(Self.text(remark, wholeNumber))
            }
            if Self.count(form) > 1 {
                ViewThatFits(in: .horizontal) {
                    inColour(marked(form))
                    rows(form)
                }
            } else if let instead {
                ViewThatFits(in: .horizontal) {
                    inColour(marked(form)).onAppear { instead.isShown(false) }
                    SidewaysScroll { _ in inColour(marked(instead.form ?? form)) }.onAppear { instead.isShown(true) }
                }
            } else if case .text = form.content {
                // As tall as its digits, as maths is, and not as a row of text: the row
                // of a line would otherwise be taller while it has a decimal.
                let size = pointSize * textScale
                SidewaysScroll(outset: size / 4) { _ in inColour(marked(form).frame(height: size * Self.digits)) }
            } else {
                SidewaysScroll { _ in inColour(marked(form)) }
            }
            if let condition { ConditionView(condition: condition).padding(.top, pointSize / 8).opacity(strength) }
            if !remark.isEmpty, !remark.leads {
                SaidOfALine(Self.text(remark, wholeNumber))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Result"))
        .accessibilityValue(
            Text(Self.spoken(form, remark: remark, condition: condition, wholeNumber: wholeNumber)))
    }

    private var strength: Double { isPassed ? Self.dimmed(isStrong: contrast == .increased) : 1 }

    /// A part of the form in its colour. The tap is the whole answer's, and what
    /// scrolls has the drag.
    private func inColour(_ part: some View) -> some View {
        Group { if isAccent { part.foregroundStyle(KeypadView.amber) } else { part } }
            .allowsHitTesting(false)
            .opacity(strength)
    }

    /// The items of a list, a row to each, beneath how many there are. They start at
    /// one place, so each `x =` is under the last. A comma would say nothing more
    /// there, but a list that ends a sentence is still one.
    private func rows(_ form: AnswerForm) -> some View {
        let count = Self.count(form)
        return VStack(alignment: .leading, spacing: pointSize / 3) {
            if !remark.leads {
                SaidOfALine(Self.counted(form, remark))
            }
            ForEach(0..<count, id: \.self) { index in
                SidewaysScroll { _ in
                    inColour(
                        HStack(alignment: Self.alignment(form), spacing: pointSize / 4) {
                            if Self.mark(form) != nil { approximately }
                            item(index, of: form)
                            if remark.leads { words(Self.separator(after: index, of: count, remark: remark) ?? ".") }
                        })
                }
            }
        }
    }

    /// The form, with its marks. Solutions stand on one baseline, as each
    /// rounded one is drawn in parts.
    private func marked(_ form: AnswerForm) -> some View {
        let count = Self.count(form)
        return HStack(alignment: Self.alignment(form), spacing: pointSize / 4) {
            if Self.mark(form) != nil { approximately }
            ForEach(0..<count, id: \.self) { index in
                item(index, of: form)
                if let mark = Self.separator(after: index, of: count, remark: remark) { words(mark) }
            }
            if remark.leads { words(".") }
        }
    }

    /// The item at `index` of a list, or the whole of any other form.
    @ViewBuilder
    private func item(_ index: Int, of form: AnswerForm) -> some View {
        switch form.content {
        case .maths(let tree): maths(tree)
        case .list(let trees): maths(trees[index])
        case .solutions(let solutions): solution(solutions[index])
        case .text(let text): number(text)
        case .cases: EmptyView()
        }
    }

    /// What goes between the items of a list, or ends its sentence.
    private func words(_ words: String) -> some View {
        Text(words).font(.system(size: pointSize * textScale, design: .serif))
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

    /// How tall a digit is, as a part of its font's size.
    nonisolated private static let digits = 0.65

    /// Whether the form is solutions of which one is rounded, each with its
    /// own mark.
    nonisolated private static func marksEach(_ form: AnswerForm) -> Bool {
        if case .solutions = form.content { true } else { false }
    }

    /// Solutions of which one is rounded are drawn in parts, on one baseline.
    nonisolated private static func alignment(_ form: AnswerForm) -> VerticalAlignment {
        marksEach(form) ? .firstTextBaseline : .center
    }

    /// The mark drawn before the form: ≈ when it is approximate, but for
    /// solutions and cases, each of which has its own.
    nonisolated static func mark(_ form: AnswerForm) -> String? {
        if marksEach(form) { return nil }
        if case .cases = form.content { return nil }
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
            case .cases(let cases): cases.spokenForm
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
