#if os(iOS)
    import SwiftUI

    /// Finds the list it is in for `LinesInPlace`, and tells it when a finger begins
    /// to drag the list, and how far the finger has moved by then. SwiftUI says that
    /// a list is scrolled a frame after it is, and not how far the finger moved.
    struct ListFinder: UIViewRepresentable {
        let places: LinesInPlace
        let edited: EditedRow

        func makeUIView(context: Context) -> Finder { Finder(places, edited) }
        func updateUIView(_ view: Finder, context: Context) {}

        final class Finder: UIView, UIGestureRecognizerDelegate {
            private let places: LinesInPlace
            private let edited: EditedRow
            /// Has the list ask of each finger that goes down on it, and takes none.
            private let fingers = UIGestureRecognizer()
            /// The first finger to go down of those on the list, and where in the
            /// window it did.
            private weak var finger: UITouch?
            private var down: CGPoint?

            init(_ places: LinesInPlace, _ edited: EditedRow) {
                (self.places, self.edited) = (places, edited)
                super.init(frame: .zero)
                isUserInteractionEnabled = false
                fingers.delegate = self
            }

            required init?(coder: NSCoder) { nil }

            override func didMoveToWindow() {
                super.didMoveToWindow()
                var above = superview
                while let view = above, !(view is UIScrollView) { above = view.superview }
                places.list?.panGestureRecognizer.removeTarget(self, action: nil)
                fingers.view?.removeGestureRecognizer(fingers)
                places.list = above as? UIScrollView
                // Only in a window, where it is told again before it goes: a list does
                // not keep what it tells alive.
                guard window != nil, let list = places.list else { return }
                list.addGestureRecognizer(fingers)
                // After the list's own, so the list has begun its drag by then.
                list.panGestureRecognizer.addTarget(self, action: #selector(dragged))
            }

            /// A finger goes down on the list.
            ///
            /// In a debug build the app is then held up for as many seconds as
            /// `OPERAND_HELD_UP` says in its environment, if it says any, as a busy
            /// app is: a test of touch has the app told of a whole drag at once so.
            func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
                if finger == nil || finger === touch || finger?.phase == .ended || finger?.phase == .cancelled {
                    (finger, down) = (touch, touch.location(in: nil))
                }
                #if DEBUG
                    let held = ProcessInfo.processInfo.environment["OPERAND_HELD_UP"].flatMap(Double.init)
                    if let held { Thread.sleep(forTimeInterval: held) }
                #endif
                return false
            }

            @objc private func dragged(_ drag: UIPanGestureRecognizer) {
                guard drag.state == .began else { return }
                // The middle of two fingers is not where either went down.
                let moved = drag.numberOfTouches == 1 ? down.map { drag.location(in: nil).y - $0.y } : nil
                places.begin(dragging: moved ?? 0, of: drag.translation(in: drag.view).y, whileShowing: edited)
            }
        }
    }
#endif
