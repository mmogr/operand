import SwiftUI

/// How a tool with an example is pressed: a tap triggers it, and a long press
/// sends `hold` and never triggers it, as only one of the two gestures is
/// recognised. VoiceOver's double tap triggers it, and its actions hold the
/// long press.
struct BadgeStyle: PrimitiveButtonStyle {
    let hold: () -> Void
    @State private var isPressed = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(isPressed ? 0.6 : 1)
            .contentShape(Rectangle())
            .onTapGesture { configuration.trigger() }
            .onLongPressGesture(perform: hold) { isPressed = $0 }
            .accessibilityAction(named: Text("Show example"), hold)
    }
}
