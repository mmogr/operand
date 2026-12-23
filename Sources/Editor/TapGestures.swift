import SwiftUI

extension View {
    /// Each tap on the expression drawn as this view, told to `tapped` as the
    /// finger lifts, with where it is and its number in a run of taps in one
    /// place, as the system counts them, from 1.
    func tapGesture(_ tapped: @escaping (CGPoint, Int) -> Void) -> some View {
        #if os(iOS)
            gesture(CountedTap(tapped: tapped))
        #else
            // For the package's tests, which make no touch.
            onTapGesture { tapped($0, 1) }
        #endif
    }
}

/// The last tap on an expression, kept while a second could follow it.
struct LastTap: Equatable {
    /// How long after the first of two taps the second may come. The system
    /// counts taps a little further apart as one run, and which of a run is a
    /// second is told by the taps before it, so one tap and then two are not
    /// taken for two and then one.
    static let patience = Duration.milliseconds(350)

    let time: ContinuousClock.Instant
    /// Whether it was itself the second of two, so the next is a first.
    let isSecond: Bool
    /// What a long press lifted before it, which stays until no second tap can
    /// follow: a change makes the view anew, and a finger that is down on the
    /// old one is lost.
    let lifted: LiftedLine?

    /// Whether a tap at `time`, number `count` of its run, is this one's second.
    /// One that starts a run is not: it is in another place.
    func isFollowed(at time: ContinuousClock.Instant, count: Int) -> Bool {
        !isSecond && count > 1 && time - self.time < Self.patience
    }
}

/// Gives VoiceOver `action` for a double tap on the view, when there is one, so
/// that it does not rest on a touch made up for the recogniser. An action makes
/// SwiftUI call the view a button, which an expression is not read as.
struct Activating: ViewModifier {
    let action: (() -> Void)?

    func body(content: Content) -> some View {
        if let action { content.accessibilityAction { action() }.accessibilityRemoveTraits(.isButton) } else { content }
    }
}

#if os(iOS)
    /// One tap of one finger. A recogniser of two taps beside it would have it
    /// wait for that one to fail, so there is none, and the count is what the
    /// system gives the touch. A view made anew by the first tap, as a line is
    /// that can now be lifted, is given the count too.
    private struct CountedTap: UIGestureRecognizerRepresentable {
        let tapped: (CGPoint, Int) -> Void

        func makeCoordinator(converter: CoordinateSpaceConverter) -> Count { Count() }

        func makeUIGestureRecognizer(context: Context) -> UITapGestureRecognizer {
            let recognizer = UITapGestureRecognizer()
            recognizer.delegate = context.coordinator
            return recognizer
        }

        func handleUIGestureRecognizerAction(_ recognizer: UITapGestureRecognizer, context: Context) {
            tapped(context.converter.localLocation, context.coordinator.count)
        }
    }

    /// Keeps the count of the touch that is down, which the recogniser does not
    /// give.
    private final class Count: NSObject, UIGestureRecognizerDelegate {
        private(set) var count = 1

        func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            count = touch.tapCount
            return true
        }
    }
#endif
