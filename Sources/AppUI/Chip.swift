import Keypad
import SwiftUI

/// One chip of the keypad's context row: its text in a capsule, ringed in
/// amber when it is the selected one, sending `action` when tapped.
struct Chip: View {
    let text: String
    var isSelected = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(text)
                .font(.callout)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Capsule().fill(Color.white.opacity(isSelected ? 0.16 : 0.08)))
                .overlay(Capsule().stroke(isSelected ? KeypadView.amber : Color.clear, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
