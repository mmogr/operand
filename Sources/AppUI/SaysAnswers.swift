import ExpressionCore
import SwiftUI
import Worksheet

/// Has VoiceOver say what comes of the line that was typed in last, as its answer
/// is not where VoiceOver is: the answer, why it has none, that it only says the
/// line again, what its `=` means, or what it waits for. It is said once it has
/// stood for `pause`, so not at each key, and after what is being said. A line
/// opened, or answered again as another is typed in, says nothing.
struct SaysAnswers: ViewModifier {
    let session: Session
    @State private var typed: LineID?

    /// How long a line says the same before it is said.
    static let pause = Duration.seconds(1)

    private struct Said: Equatable {
        let line: LineID
        let words: String
    }

    private var said: Said? {
        guard session.held.moving == nil, let line = typed.flatMap(session.history.present.line) else { return nil }
        return session.said(of: line).map { Said(line: line.id, words: $0) }
    }

    func body(content: Content) -> some View {
        content
            .onChange(of: Edited(line: session.editing, tree: session.lineEditor.tree)) { was, now in
                if was.line == now.line, was.tree != now.tree { typed = now.line }
            }
            .task(id: said) {
                guard let said, (try? await Task.sleep(for: Self.pause)) != nil, said.line == typed else { return }
                var words = AttributedString(said.words)
                words.accessibilitySpeechAnnouncementPriority = .low
                AccessibilityNotification.Announcement(words).post()
            }
    }

    private struct Edited: Equatable {
        let line: LineID
        let tree: ExpressionTree
    }
}

extension Session {
    /// What is at the right of `line`, in the words VoiceOver reads it in, or `nil`
    /// while nothing is.
    func said(of line: Worksheet::Line) -> String? {
        if let progress = progress(of: line) { return progress.sentence }
        if line.state.isWaiting { return line.sentence }
        if line.answerRepeatsTheLine { return SameMark.words }
        let wholeNumber = history.present.wholeNumberName(for: line)
        let form = form(of: line, wholeNumber: wholeNumber)
        if let form {
            return AnswerView.spoken(
                form, remark: line.state.remark, condition: line.state.condition, wholeNumber: wholeNumber)
        }
        return sentence(of: line, shownAs: form)
    }
}
