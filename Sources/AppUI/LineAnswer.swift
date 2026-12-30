import Editor
import SwiftUI
import Worksheet

/// What is at a line's right: its answer, a quiet mark when the answer only
/// says the line again, or, while it waits, the mark that cancels it. A line with
/// no answer says why, or, as `f(x) = x²`, what its `=` means. The edited line's
/// answer is in amber.
///
/// A line that waits has the room of the quiet mark before it shows its own, so
/// its row stays as it is as either comes.
///
/// Of a line `held` as it was it is the answer the line had, dimmed, as a
/// slider has passed what it was worked out from: no touch turns it and
/// VoiceOver does not read it. Of the line whose slider moves, and of one that
/// shows that it waits, it only keeps its room.
struct LineAnswer: View {
    let session: Session
    let line: Worksheet::Line
    let held: HeldAnswers.Held?
    let pointSize: Double
    @TextScale private var textScale

    var body: some View {
        let progress = held == nil || session.held.moving == nil ? session.progress(of: line) : nil
        ZStack(alignment: .trailing) {
            result(of: held?.line ?? line)
                .opacity(held.map { $0.isMoving || progress != nil } == true ? 0 : 1)
                .allowsHitTesting(held == nil)
                .accessibilityHidden(held != nil)
            if let progress { WaitingView(progress: progress) { session.cancel(line.id) } }
        }
    }

    @ViewBuilder
    private func result(of line: Worksheet::Line) -> some View {
        if line.state.isWaiting, line.sentence == nil {
            SameMark().hidden()
        } else if line.answerRepeatsTheLine {
            SameMark()
        } else {
            let wholeNumber = session.history.present.wholeNumberName(for: line)
            AnswerView(
                form: session.shown.form(of: line, wholeNumber: wholeNumber), sentence: line.sentence,
                remark: line.state.remark, condition: line.state.condition, wholeNumber: wholeNumber,
                isAccent: line.id == session.editing,
                isPassed: held != nil,
                reach: TouchReach.ofAnswer(
                    pointSize: pointSize, side: TouchReach.side(fontSize: pointSize * textScale)),
                pointSize: pointSize
            ) { session.turn(line) }
        }
    }
}

/// The quiet mark of a line whose answer only says the line again.
struct SameMark: View {
    static let words = "Worked out, the same as the line"

    var body: some View {
        Image(systemName: "checkmark")
            .font(.callout)
            .foregroundStyle(Quiet.words)
            // A tick has a trait of its own, by which VoiceOver called it selected.
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(Self.words))
    }
}
