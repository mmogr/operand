import Keypad
import SwiftUI

/// One chip of the keypad's context row: its text in a capsule, ringed in
/// amber when it is the selected one and written in amber when it is an
/// operation's badge, sending `action` when tapped.
struct Chip: View {
    let text: String
    var isSelected = false
    var isAccent = false
    /// What a long press sends, for a chip that has one.
    var hold: (() -> Void)?
    let action: () -> Void

    var body: some View {
        if let hold { button.buttonStyle(BadgeStyle(hold: hold)) } else { button.buttonStyle(.plain) }
    }

    private var button: some View {
        Button(action: action) {
            Text(text)
                .font(.callout)
                .foregroundStyle(isAccent ? KeypadView.amber : .primary)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Capsule().fill(Color.white.opacity(isSelected ? 0.16 : 0.08)))
                .overlay(Capsule().stroke(isSelected ? KeypadView.amber : Color.clear, lineWidth: 1.5))
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
