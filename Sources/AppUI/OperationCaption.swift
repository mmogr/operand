import Editor
import ExpressionCore
import Operations
import SwiftUI
import Worksheet

/// The name of the operation that made a line, or that an example is of, as
/// its badge gives it, small and quiet above what the line holds, then what
/// it put in place of what, `x = 2`, if it did. Each is an element of its
/// own, before the expression, so VoiceOver reads the name first.
struct OperationCaption: View {
    let name: String
    let replacement: ExpressionTree?

    var body: some View {
        if let replacement {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    text
                    drawn(replacement)
                }
                VStack(alignment: .leading, spacing: 2) {
                    text
                    ScrollView(.horizontal, showsIndicators: false) { drawn(replacement) }
                }
            }
        } else {
            text
        }
    }

    private var text: some View {
        Text(name).font(.caption).foregroundStyle(Quiet.words)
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
