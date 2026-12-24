import SwiftUI

/// Delete, in the context row while a whole line is selected: a trash can
/// and the word, in red, as no other chip is. In the largest text sizes the
/// trash can alone, so the badges beside it have room.
struct DeleteChip: View {
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var textSize

    /// A red that reads on graphite.
    static let red = Color(red: 0xFF / 255, green: 0x8A / 255, blue: 0x80 / 255)

    var body: some View {
        Button(role: .destructive, action: action) {
            Group {
                if textSize.isAccessibilitySize {
                    Image(systemName: "trash")
                } else {
                    Label("Delete", systemImage: "trash").labelStyle(.titleAndIcon)
                }
            }
            .font(.callout)
            .foregroundStyle(Self.red)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Capsule().fill(Self.red.opacity(0.12)))
            .overlay(Capsule().strokeBorder(Self.red.opacity(0.5)))
        }
        .buttonStyle(.plain)
        .fixedSize()
        .accessibilityLabel(Text("Delete"))
        .accessibilityHint(Text("Removes the line."))
    }
}
