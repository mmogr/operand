#if os(iOS)
    import SwiftUI

    /// Keeps a list that is at rest at its end there while the system's keyboard goes,
    /// as a title is done with and the keypad comes back under the list.
    ///
    /// The list has the keypad's room no longer at once, and that keyboard is still
    /// over the foot of both. The system takes the room it has over the list from the
    /// list, and gives it back in one step a few frames later, but moves what is drawn
    /// both ways over the third of a second in which the keyboard goes. So the lines
    /// went down at once and came back slowly, though the list was in the end where it
    /// began, or, for lines a little taller than the list, at its top. So the list is
    /// put at its end again each time it is moved from there, before anything is
    /// drawn, and what moves its lines meanwhile is taken away.
    @MainActor final class KeptAtItsEnd {
        private var moved: NSKeyValueObservation?
        private var keyboard: [any NSObjectProtocol] = []
        /// Whether the keyboard has begun to go.
        private var isKept = false

        /// Keeps `list`, which is at rest at its end as a title begins to be typed, there
        /// from when the keyboard begins to go until it is gone, or `letGo()`. By the
        /// time that begins the list can have been moved for the keypad already, so
        /// whether it is at its end is not asked then.
        func hold(_ list: UIScrollView) {
            letGo()
            moved = list.observe(\.contentOffset) { [weak self] list, _ in
                MainActor.assumeIsolated { self?.putBack(list) }
            }
            on(UIResponder.keyboardWillHideNotification) { [weak list] end in
                end.isKept = true
                if let list { end.putBack(list) }
            }
            on(UIResponder.keyboardDidHideNotification) { $0.letGo() }
        }

        /// The list goes where it is put: a finger is on it, or it is to show a line.
        func letGo() {
            (moved, isKept) = (nil, false)
            for each in keyboard { NotificationCenter.default.removeObserver(each) }
            keyboard = []
        }

        private func on(_ name: Notification.Name, _ change: @escaping @MainActor (KeptAtItsEnd) -> Void) {
            keyboard.append(
                NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { if let self { change(self) } }
                })
        }

        /// The end is counted without the keyboard, which takes none of the list once
        /// it is gone.
        private func putBack(_ list: UIScrollView) {
            guard !list.isTracking, !list.isDecelerating else { return letGo() }
            guard isKept else { return }
            let end = list.contentSize.height - list.bounds.height
            if abs(list.contentOffset.y - end) > 0.5 { list.contentOffset.y = end }
            for layer in [list.layer] + list.subviews.map(\.layer) {
                for key in layer.animationKeys() ?? [] where key.hasPrefix("position") || key.hasPrefix("bounds") {
                    layer.removeAnimation(forKey: key)
                }
            }
        }
    }
#endif
