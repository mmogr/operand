import Editor
import EngineInterface
import ExpressionCore
import Keypad
import SwiftUI
import Worksheet

/// What is so in one case of an answer: its solutions, then what is said beside them
/// and what the letters for its numbers are, or the sentence that is all there is.
///
/// The solutions of several unknowns are on a row each, with "or" before all but the
/// first, and what each gives is never on two rows. Those of one unknown are on one row
/// where they fit. One too wide by itself scrolls sideways, and above solutions on rows
/// is how many there are, as the last can be out of sight.
struct CaseView: View {
    let one: CaseForm
    let isAccent: Bool
    let strength: Double
    let pointSize: Double
    @TextScale private var textScale

    var body: some View {
        VStack(alignment: .trailing, spacing: pointSize / 8) {
            if one.remark.leads { SaidOfALine(AnswerView.text(one.remark, nil)) }
            switch one.content {
            case .sentence(let sentence):
                Text(sentence).font(.callout).multilineTextAlignment(.trailing).opacity(strength)
                    .padding(.top, pointSize / 8)
            case .solutions(let solutions): self.solutions(solutions)
            }
            if !one.remark.isEmpty, !one.remark.leads { SaidOfALine(AnswerView.text(one.remark, nil)) }
            ForEach(one.numbers, id: \.self) { SaidOfALine($0) }
        }
        // The tap is the whole answer's, and what scrolls has the drag.
        .contentShape(Rectangle())
    }

    @ViewBuilder private func solutions(_ solutions: [SolutionForm]) -> some View {
        if solutions.count == 1, !one.remark.leads {
            alone(solutions[0])
        } else if solutions.contains(where: { $0.parts.count > 1 || !$0.held.isEmpty }) {
            rows(solutions)
        } else {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: pointSize / 4) {
                    ForEach(solutions.indices, id: \.self) { index in
                        if index > 0, one.separator(before: index) == Said.orElse {
                            orElse.padding(.horizontal, pointSize / 8)
                        }
                        parts(solutions[index])
                        mark(after: index)
                    }
                }
                rows(solutions)
            }
        }
    }

    /// A solution to a row, all from one place, so that each `x =` is under the last.
    private func rows(_ solutions: [SolutionForm]) -> some View {
        let isOr = one.separator(before: 1) == Said.orElse
        return VStack(alignment: .trailing, spacing: pointSize / 6) {
            if !one.remark.leads { SaidOfALine(one.counted) }
            VStack(alignment: .leading, spacing: pointSize / 3) {
                ForEach(solutions.indices, id: \.self) { index in
                    SidewaysScroll { _ in
                        HStack(alignment: .firstTextBaseline, spacing: pointSize / 3) {
                            if isOr { orElse.opacity(index == 0 ? 0 : 1) }
                            parts(solutions[index])
                            if !solutions[index].held.isEmpty { held(solutions[index].held) }
                            if one.remark.leads { mark(after: index) }
                        }
                    }
                }
            }
        }
    }

    /// The only solution, with what its numbers are held to beside it, or beneath.
    @ViewBuilder private func alone(_ solution: SolutionForm) -> some View {
        if solution.held.isEmpty {
            SidewaysScroll { _ in parts(solution) }
        } else {
            BesideOrBeneath(gap: pointSize / 2, spacing: pointSize / 8, isOnOneBaseline: true) {
                SidewaysScroll { _ in parts(solution) }
                StatementsView(lead: Said.ofANumber, statements: solution.held, colour: Quiet.words)
            }
        }
    }

    private func held(_ statements: [ConditionForm.Statement]) -> some View {
        StatementsView(lead: Said.ofANumber, statements: statements, colour: Quiet.words).fixedSize()
    }

    /// What goes after the solution at `index`, where that is no "or" before the next.
    @ViewBuilder private func mark(after index: Int) -> some View {
        let next = index + 1 < one.count ? one.separator(before: index + 1) : one.remark.leads ? "." : nil
        if let next, next != Said.orElse { inColour(sign(next)) }
    }

    private var orElse: some View { SaidOfALine(Said.orElse) }

    private func parts(_ solution: SolutionForm) -> some View {
        inColour(
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                ForEach(solution.parts.indices, id: \.self) { index in
                    if index > 0 { sign(",").padding(.trailing, pointSize * textScale / 2) }
                    pieces(solution.parts[index].pieces)
                }
            })
    }

    private func pieces(_ pieces: [SolutionForm.Piece]) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: pointSize / 4) {
            ForEach(pieces.indices, id: \.self) { index in
                switch pieces[index] {
                case .maths(let tree): ExpressionView(tree, pointSize: pointSize)
                case .sign(let relation):
                    MathFont.stixTwo?.upright(relation.sign, size: pointSize * textScale) ?? sign(relation.sign)
                case .approximately: Text("≈").font(.system(size: pointSize * textScale))
                }
            }
        }
    }

    private func sign(_ sign: String) -> Text { Text(sign).font(.system(size: pointSize * textScale, design: .serif)) }

    private func inColour(_ part: some View) -> some View {
        Group { if isAccent { part.foregroundStyle(KeypadView.amber) } else { part } }
            .allowsHitTesting(false)
            .opacity(strength)
    }
}
