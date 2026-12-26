import Keypad
import SwiftUI

/// A section's divider: a rule with the section's title, edited in place,
/// and, when the section is folded, how many lines it holds. A tap on the
/// divider, away from its title, sends `toggle`, which folds the section or
/// unfolds it; each edit to the title is sent to `retitle`, and `typing` is told
/// as the title begins to be typed and as it no longer is.
struct DividerRow: View {
    let title: String
    let isFolded: Bool
    let lineCount: Int
    let retitle: (String) -> Void
    let toggle: () -> Void
    let typing: (Bool) -> Void
    @FocusState private var isTyped: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: isFolded ? "chevron.right" : "chevron.down")
                .foregroundStyle(KeypadView.amber)
                .accessibilityHidden(true)
            TextField(
                "Section title", text: Binding(get: { title }, set: { retitle($0) }),
                prompt: Text("Untitled section").foregroundStyle(Quiet.words)
            )
            .font(.headline)
            .textFieldStyle(.plain)
            .fixedSize()
            .focused($isTyped)
            .onChange(of: isTyped) { typing(isTyped) }
            // A row that goes is not told that its field lost the focus, nor one
            // that comes straight back that its field has it still, as when the
            // list gets shorter.
            .onAppear { if isTyped { typing(true) } }
            .onDisappear { typing(false) }
            .accessibilityLabel(Text("Section title"))
            Rectangle().fill(Quiet.divider).frame(height: 1)
            if isFolded {
                Text(Self.folded(lineCount)).font(.caption).foregroundStyle(Quiet.words)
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
