import SwiftUI
import Worksheet

/// What is at a line's right: its answer, a quiet mark when the answer only
/// says the line again, or, while it waits, what it shows then and Cancel. The
/// edited line's answer is in amber.
///
/// Of a line `held` as it was it is the answer the line had, dimmed, as a
/// slider has passed what it was worked out from: no touch turns it and
/// VoiceOver does not read it. Of the line whose slider moves it only keeps
/// its room.
struct LineAnswer: View {
    let session: Session
    let line: Worksheet::Line
    let held: HeldAnswers.Held?
    let pointSize: Double

    var body: some View {
        if held == nil || session.held.moving == nil, let progress = session.progress(of: line) {
            WaitingView(progress: progress) { session.cancel(line.id) }
        } else {
            result(of: held?.line ?? line)
                .opacity(held.map { $0.isMoving ? 0 : 0.5 } ?? 1)
                .allowsHitTesting(held == nil)
                .accessibilityHidden(held != nil)
        }
    }

    @ViewBuilder
    private func result(of line: Worksheet::Line) -> some View {
        if line.answerRepeatsTheLine {
            Image(systemName: "checkmark")
                .font(.callout)
                .foregroundStyle(.secondary)
                .accessibilityLabel(Text("Worked out, the same as the line"))
        } else {
            let wholeNumber = session.history.present.wholeNumberName(for: line)
            AnswerView(
                form: session.shown.form(of: line, wholeNumber: wholeNumber), sentence: line.state.sentence,
                remark: line.state.remark, wholeNumber: wholeNumber, isAccent: line.id == session.editing,
                pointSize: pointSize
            ) { session.turn(line) }
        }
    }
}
