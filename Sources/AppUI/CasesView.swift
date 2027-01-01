import Editor
import ExpressionCore
import Keypad
import SwiftUI
import Worksheet

/// An answer of several cases, of several unknowns, or with numbers left free, as
/// `AnswerView` shows one that is no single form of maths: the usual case, with where it
/// holds beneath it in quiet words, and a button beside those that opens the others
/// below, or every case where none is usual. What the engine did not work out is said
/// last of all.
struct CasesView: View {
    let form: CasesForm
    /// Whether its maths is in amber, as that of the edited line is.
    let isAccent: Bool
    /// How strong it is, where it is dimmed.
    let strength: Double
    /// What opens and closes the others; `nil` where they are only spoken of, as in a
    /// row that is itself a button.
    let others: Others?
    /// The font size of its maths in points at the default text size.
    let pointSize: Double
    let turn: (() -> Void)?
    /// The size of its words, which are those of a remark, in points.
    @ScaledMetric(relativeTo: .footnote) private var words = 13.0

    /// Whether the other cases are shown, and what shows them or no longer does.
    struct Others {
        let isShown: Bool
        let toggle: () -> Void
    }

    var body: some View {
        VStack(alignment: .trailing, spacing: 0) {
            ForEach(form.shown.indices, id: \.self) { index in
                if index > 0 { rule }
                if hasMore { usual(form.shown[index]) } else { oneCase(form.shown[index]) }
            }
            if !form.others.isEmpty, others?.isShown == true {
                ForEach(form.others.indices, id: \.self) { index in
                    // The first is under the button, which has room of its own beneath it.
                    if index > 0 { rule } else { line.padding(.bottom, gap * 2) }
                    oneCase(form.others[index])
                }
            }
            if form.leavesSomeOut, form.others.isEmpty ? !hasMore : others?.isShown == true {
                SaidOfALine(Said.otherCasesNotGiven).padding(.top, gap * 2)
            }
        }
    }

    /// Whether the one case shown is not all, which is said beside where it holds.
    private var hasMore: Bool { form.shown.count == 1 && (!form.others.isEmpty || form.leavesSomeOut) }

    private var gap: Double { pointSize / 8 }

    private var line: some View { Rectangle().fill(Quiet.divider).frame(height: 1).accessibilityHidden(true) }

    private var rule: some View { line.padding(.vertical, gap * 3) }

    /// A case with where it holds beneath it.
    private func oneCase(_ one: CaseForm) -> some View {
        said(one) {
            CaseView(one: one, isAccent: isAccent, strength: strength, pointSize: pointSize)
            if let condition = one.condition { holds(condition).padding(.top, gap) }
        }
    }

    /// The usual case, and beside where it holds the button that opens the others, or
    /// beneath it where they do not fit on one row; or in its place that they are not known.
    private func usual(_ one: CaseForm) -> some View {
        VStack(alignment: .trailing, spacing: 0) {
            said(one) { CaseView(one: one, isAccent: isAccent, strength: strength, pointSize: pointSize) }
            if let condition = one.condition {
                BesideOrBeneath(gap: words * 1.5, spacing: 0, rule: words * 2) {
                    holds(condition).padding(.vertical, gap).accessibilityHidden(true)
                    Rectangle().fill(Quiet.divider).accessibilityHidden(true)
                    opens
                }
            } else {
                opens
            }
        }
    }

    private func holds(_ condition: ConditionForm) -> some View {
        ConditionView(condition: condition, isOfACase: true).opacity(strength)
    }

    @ViewBuilder private var opens: some View {
        if form.others.isEmpty {
            SaidOfALine(Said.otherCasesNotGiven).padding(.vertical, gap)
        } else if let others {
            OtherCasesButton(isShown: others.isShown, toggle: others.toggle)
        } else {
            SaidOfALine(Said.thereAreOtherCases).padding(.vertical, gap)
        }
    }

    /// One case as VoiceOver has it, which reads it whole and where it holds first, and
    /// turns the answer.
    private func said(_ one: CaseForm, @ViewBuilder _ drawn: () -> some View) -> some View {
        VStack(alignment: .trailing, spacing: 0, content: drawn)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Result"))
            .accessibilityValue(Text(one.spokenForm))
            .modifier(Turns(turn: turn))
    }
}

/// Has VoiceOver say of a result that it turns, where it does.
struct Turns: ViewModifier {
    let turn: (() -> Void)?

    func body(content: Content) -> some View {
        if let turn {
            content
                .accessibilityAddTraits(.isButton)
                .accessibilityHint(Text("Turns the result to its next form."))
                .accessibilityAction { turn() }
        } else {
            content
        }
    }
}

/// The button that opens the other cases of an answer, and closes them: its name and a
/// chevron in amber, which takes a touch 44 points tall.
struct OtherCasesButton: View {
    let isShown: Bool
    let toggle: () -> Void
    private static let touch = 44.0

    var body: some View {
        Button(action: toggle) {
            // The chevron is a part of the words, so it is after the last of them where they
            // are on two rows.
            Text("\(Said.otherCases) \(Image(systemName: isShown ? "chevron.up" : "chevron.down"))")
                .multilineTextAlignment(.trailing)
                .font(SaidOfALine.font.weight(.medium))
                .foregroundStyle(KeypadView.amber)
                .frame(minWidth: Self.touch, minHeight: Self.touch, alignment: .trailing)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(Said.otherCases))
        .accessibilityValue(Text(isShown ? "Shown" : "Hidden"))
        .accessibilityHint(Text(isShown ? "Hides them." : "Shows them beneath."))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, toggle)
    }
}
