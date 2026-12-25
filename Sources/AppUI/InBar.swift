import SwiftUI

extension View {
    /// Tells `tell` whether this, the label of a button, is in a bar. The system
    /// takes a button that has no room out of the window, and puts it back once it
    /// has. It is asked of the window, as `onAppear` comes after `onDisappear` for a
    /// button that had no room when its tab was first shown. On the Mac, where the
    /// tests run, nothing is told.
    func inBar(_ tell: @escaping @MainActor (Bool) -> Void) -> some View {
        #if os(iOS)
            background { InBar(tell: tell) }
        #else
            self
        #endif
    }
}

#if os(iOS)
    private struct InBar: UIViewRepresentable {
        let tell: @MainActor (Bool) -> Void

        func makeUIView(context: Context) -> Mark { Mark() }
        func updateUIView(_ mark: Mark, context: Context) { mark.tell = tell }

        final class Mark: UIView {
            var tell: (@MainActor (Bool) -> Void)?

            override func didMoveToWindow() {
                super.didMoveToWindow()
                // The bar is still being laid out, and a view is not to be told
                // of a change until that is done.
                Task { tell?(window != nil) }
            }
        }
    }
#endif
