import ExpressionCore
import SwiftUI

/// A selection's path to the line's own row, as chips in the keypad's
/// context row, the narrowest first and the selected level in amber. A tap
/// on a chip sends its level to `select`.
struct PathChips: View {
    let levels: [SelectionLevel]
    let selected: Selection?
    let select: (SelectionLevel) -> Void

    var body: some View {
        HStack(spacing: 6) {
            ForEach(levels, id: \.self) { level in
                Chip(text: level.name, isSelected: level.selection == selected) { select(level) }
                    .accessibilityIdentifier("path \(level.name)")
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }
}
