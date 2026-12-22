import ExpressionCore
import SwiftUI

/// The matrix edits offered at the cursor, as chips in the keypad's context
/// row. A tap on a chip sends its edit to `apply`.
struct MatrixChips: View {
    let edits: [MatrixEdit]
    let apply: (MatrixEdit) -> Void

    var body: some View {
        HStack(spacing: 6) {
            ForEach(edits, id: \.self) { edit in
                Chip(text: edit.name) { apply(edit) }
                    .accessibilityIdentifier("matrix \(edit.name)")
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }
}
