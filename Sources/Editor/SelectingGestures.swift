import SwiftUI

extension View {
    /// The touches that select in the expression drawn as this view. A press
    /// held selects where it is and then follows the finger anywhere, and a
    /// drag that begins mostly sideways follows it too. Each sends where it
    /// began and where it is to `select` as it goes, and to `isSelecting`
    /// when it begins and ends. A press held does nothing while `canHold` is
    /// false, and a drag nothing if `canDrag` was false when the finger went
    /// down. A touch that is neither is left to the scroll views around it.
    func selectingGestures(
        canHold: Bool, canDrag: Bool, isSelecting: @escaping (Bool) -> Void,
        select: @escaping (CGPoint, CGPoint) -> Void
    ) -> some View {
        #if os(iOS)
            gesture(HoldGesture(canHold: canHold, isSelecting: isSelecting, select: select))
                .gesture(SidewaysGesture(canDrag: canDrag, isSelecting: isSelecting, select: select))
        #else
            self
        #endif
    }
}

/// Which drags select, and which are left to scroll the lines.
enum Sideways {
    /// Whether a drag that has moved by `translation` is mostly sideways.
    static func isMostly(_ translation: CGPoint) -> Bool {
        abs(translation.x) > 2 * abs(translation.y)
    }
}

#if os(iOS)
    /// A press held still for a moment, and the drag after it. UIKit's
    /// recogniser is used as it fails as soon as the finger moves before
    /// then, so the scroll view has the touch. SwiftUI's long press before a
    /// drag holds the scroll view back.
    private struct HoldGesture: UIGestureRecognizerRepresentable {
        let canHold: Bool
        let isSelecting: (Bool) -> Void
        let select: (CGPoint, CGPoint) -> Void

        /// How long a press is held before it selects, in seconds.
        static let duration = 0.4

        func makeCoordinator(converter: CoordinateSpaceConverter) -> Hold { Hold() }

        func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
            let recognizer = UILongPressGestureRecognizer()
            recognizer.minimumPressDuration = Self.duration
            recognizer.delegate = context.coordinator
            context.coordinator.canHold = canHold
            return recognizer
        }

        func updateUIGestureRecognizer(_ recognizer: UILongPressGestureRecognizer, context: Context) {
            context.coordinator.canHold = canHold
        }

        func handleUIGestureRecognizerAction(_ recognizer: UILongPressGestureRecognizer, context: Context) {
            let place = context.converter.localLocation
            switch recognizer.state {
            case .began:
                context.coordinator.start = place
                isSelecting(true)
                select(place, place)
            case .changed: select(context.coordinator.start, place)
            default: isSelecting(false)
            }
        }
    }

    /// Where a press held began, and whether one may begin.
    private final class Hold: NSObject, UIGestureRecognizerDelegate {
        var start = CGPoint.zero
        var canHold = true

        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool { canHold }
    }

    /// A drag of one finger that begins mostly sideways. One that does not
    /// fails there, so the scroll view has the touch.
    private struct SidewaysGesture: UIGestureRecognizerRepresentable {
        let canDrag: Bool
        let isSelecting: (Bool) -> Void
        let select: (CGPoint, CGPoint) -> Void

        func makeCoordinator(converter: CoordinateSpaceConverter) -> OnlySideways { OnlySideways() }

        func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
            let recognizer = UIPanGestureRecognizer()
            recognizer.maximumNumberOfTouches = 1
            recognizer.delegate = context.coordinator
            context.coordinator.canDrag = canDrag
            return recognizer
        }

        func updateUIGestureRecognizer(_ recognizer: UIPanGestureRecognizer, context: Context) {
            context.coordinator.canDrag = canDrag
        }

        func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
            switch recognizer.state {
            case .began, .changed:
                let (place, moved) = (context.converter.localLocation, context.coordinator.moved(recognizer))
                if recognizer.state == .began { isSelecting(true) }
                select(CGPoint(x: place.x - moved.x, y: place.y - moved.y), place)
            default: isSelecting(false)
            }
        }
    }

    /// Lets a drag begin only sideways, and keeps where the finger went down:
    /// the recogniser's own translation leaves out the movement before it
    /// began.
    private final class OnlySideways: NSObject, UIGestureRecognizerDelegate {
        /// Whether a drag may select, and whether the one that has begun may,
        /// which is settled as the finger goes down.
        var canDrag = true
        private var isAllowed = true
        private var start = CGPoint.zero

        /// How far the finger is from where it went down.
        func moved(_ recognizer: UIGestureRecognizer) -> CGPoint {
            let place = recognizer.location(in: recognizer.view)
            return CGPoint(x: place.x - start.x, y: place.y - start.y)
        }

        func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            if recognizer.numberOfTouches == 0 { (start, isAllowed) = (touch.location(in: recognizer.view), canDrag) }
            return true
        }

        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            isAllowed && Sideways.isMostly(moved(recognizer))
        }
    }
#endif
