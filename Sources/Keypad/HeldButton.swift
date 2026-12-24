import SwiftUI

/// A button that does `press` when it is tapped and `hold`, once, when it is
/// held for half a second. The two are apart: a hold is no press as the
/// finger lifts, does not go on while the finger stays, and presses one after
/// another are never a hold, however quick. VoiceOver has the hold as an
/// action, `holdName`.
struct HeldButton<Label: View>: View {
    let holdName: String
    let hold: () -> Void
    let press: () -> Void
    @ViewBuilder let label: Label
    @State private var touch = HeldTouch()

    var body: some View {
        Button {
            if touch.lifts() { press() }
        } label: {
            label
        }
        .simultaneousGesture(
            LongPressGesture(minimumDuration: HeldTouch.duration)
                .onChanged { _ in touch.begins() }
                .onEnded { _ in
                    touch.isHeld()
                    hold()
                }
        )
        .accessibilityAction(named: Text(holdName), hold)
    }
}

/// Whether the touch on a button has been a hold, so that its end is no
/// press.
struct HeldTouch {
    /// How many seconds a touch lasts before it is a hold.
    static let duration = 0.5
    private var wasHeld = false

    mutating func begins() { wasHeld = false }
    mutating func isHeld() { wasHeld = true }

    /// The button's touch ends on it, or VoiceOver activates it, which is a
    /// touch with no beginning; whether that is a press.
    mutating func lifts() -> Bool {
        defer { wasHeld = false }
        return !wasHeld
    }
}
