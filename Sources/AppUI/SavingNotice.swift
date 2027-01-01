import SwiftUI

/// What is said about saving while the latest save has failed: above the list of
/// lines and outside what it scrolls, so it is on screen wherever the lines are.
/// It looks as `NoticeRow` does among the lines and has the margins of a row, at
/// `pointSize`, the size of a line's font, with a rule beneath it where the lines
/// are cut off. Nothing dismisses it: it goes when a save succeeds. The list is as
/// much shorter while it shows (`EditedRow`, `LinesInPlace.stay`). Where the
/// sentence would leave the lines too little room, as in the largest text on a
/// closed phone, its words are drawn smaller, down to half their size, before any
/// is left out. It grows with the text to the second of the largest sizes and no
/// further, as its sign takes width from the words and is not drawn smaller with them.
/// VoiceOver is told of the sentence as it comes, and of another that takes its place.
struct SavingNotice: View {
    let session: Session
    let pointSize: Double
    /// Tells VoiceOver something, as an announcement. A test gives its own, to
    /// hold what is told with no VoiceOver.
    var announce: @MainActor (AttributedString) -> Void = { AccessibilityNotification.Announcement($0).post() }

    var body: some View {
        VStack(spacing: 0) {
            if let sentence = session.savingSentence {
                NoticeRow(sentence: sentence, dismiss: nil)
                    .minimumScaleFactor(0.5)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                    .padding(.horizontal).padding(.vertical, pointSize / 4)
                Rectangle().fill(Quiet.rule).frame(height: 1).padding(.horizontal, LineGround.margin)
                    .accessibilityHidden(true)
            }
        }
        .onChange(of: session.savingSentence) { _, sentence in
            if let sentence { announce(Self.announcement(of: sentence)) }
        }
    }

    /// What VoiceOver is told as `sentence` comes: the sentence, said at once and
    /// in place of what is being said, as nothing else on screen says that the
    /// reader's work is not kept.
    static func announcement(of sentence: String) -> AttributedString {
        var words = AttributedString(sentence)
        words.accessibilitySpeechAnnouncementPriority = .high
        return words
    }
}
