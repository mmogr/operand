import Editor
import ExpressionCore
import Operations
import SwiftUI
import Worksheet

/// The name of the operation that made a line, or that an example is of, as
/// its badge gives it, small and quiet above what the line holds, then what
/// it put in place of what, `x = 2`, if it did, or a note of what else is so.
/// Each is an element of its own, before the expression, so VoiceOver reads
/// the name first.
struct OperationCaption: View {
    let name: String
    let replacement: ExpressionTree?
    /// Beside the name where the two fit, and otherwise beneath it.
    var note: String?

    var body: some View {
        if let replacement {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    text
                    drawn(replacement)
                }
                VStack(alignment: .leading, spacing: 2) {
                    text
                    SidewaysScroll { _ in drawn(replacement) }
                }
            }
        } else if let note {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    text
                    words(note).lineLimit(1)
                }
                VStack(alignment: .leading, spacing: 2) {
                    text
                    words(note)
                }
            }
        } else {
            text
        }
    }

    private var text: some View { words(name) }

    private func words(_ words: String) -> some View {
        Text(words).font(.caption).foregroundStyle(Quiet.words).accessibilityLabel(Text(Said.spoken(words)))
    }

    private func drawn(_ replacement: ExpressionTree) -> some View {
        ExpressionView(replacement, pointSize: 16).foregroundStyle(Quiet.words).allowsHitTesting(false)
    }

    /// The name of the operation that made a line of `origin`, as
    /// "Differentiate by x".
    nonisolated static func name(_ origin: Origin) -> String? {
        OperationTable.badge(of: origin.operation, arguments: origin.arguments)
    }
}
