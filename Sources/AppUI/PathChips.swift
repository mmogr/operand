import ExpressionCore
import Keypad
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
                let isSelected = level.selection == selected
                Button {
                    select(level)
                } label: {
                    Text(level.name)
                        .font(.callout)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(Color.white.opacity(isSelected ? 0.16 : 0.08)))
                        .overlay(Capsule().stroke(isSelected ? KeypadView.amber : Color.clear, lineWidth: 1.5))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("path \(level.name)")
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }
}
