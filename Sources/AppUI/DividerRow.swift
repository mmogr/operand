import Keypad
import SwiftUI

/// A section's divider: a rule with the section's title, edited in place,
/// and, when the section is folded, how many lines it holds. A tap on the
/// divider, away from its title, sends `toggle`, which folds the section or
/// unfolds it; each edit to the title is sent to `retitle`.
struct DividerRow: View {
    let title: String
    let isFolded: Bool
    let lineCount: Int
    let retitle: (String) -> Void
    let toggle: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: isFolded ? "chevron.right" : "chevron.down")
                .foregroundStyle(KeypadView.amber)
                .accessibilityHidden(true)
            TextField("Untitled section", text: Binding(get: { title }, set: { retitle($0) }))
                .font(.headline)
                .textFieldStyle(.plain)
                .fixedSize()
                .accessibilityLabel(Text("Section title"))
            Rectangle().fill(Color.white.opacity(0.2)).frame(height: 1)
            if isFolded {
                Text(Self.folded(lineCount)).font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .onTapGesture(perform: toggle)
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: Text(isFolded ? "Unfold section" : "Fold section")) { toggle() }
    }

    /// What a folded divider says of the lines it hides.
    nonisolated static func folded(_ count: Int) -> String {
        count == 1 ? "1 line folded" : "\(count) lines folded"
    }
}
