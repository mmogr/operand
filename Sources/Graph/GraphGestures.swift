import SwiftUI

extension View {
    /// The drag and the pinch of a graph, on this view alone, so a touch on
    /// the worksheet beside it is never the graph's.
    func graphGestures(_ model: GraphModel) -> some View {
        #if os(iOS)
            gesture(PanGesture(model: model)).gesture(PinchGesture(model: model))
        #else
            self
        #endif
    }
}

#if os(iOS)
    /// A drag of one finger or two moves the window with them. UIKit's
    /// recogniser is used as it can refuse a third finger, which is the
    /// system's undo gesture, and as it follows the middle of two, so a pinch
    /// that also moves keeps the places under the fingers there.
    private struct PanGesture: UIGestureRecognizerRepresentable {
        let model: GraphModel

        func makeCoordinator(converter: CoordinateSpaceConverter) -> Together { Together() }

        func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
            let recognizer = UIPanGestureRecognizer()
            recognizer.maximumNumberOfTouches = 2
            recognizer.delegate = context.coordinator
            return recognizer
        }

        func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
            guard recognizer.state == .began || recognizer.state == .changed, let view = recognizer.view else { return }
            let moved = recognizer.translation(in: view)
            recognizer.setTranslation(.zero, in: view)
            model.pan(by: CGSize(width: moved.x, height: moved.y))
        }
    }

    /// A pinch of two fingers scales the window about the place between
    /// them. Three are the system's copy and paste, and are let be.
    private struct PinchGesture: UIGestureRecognizerRepresentable {
        let model: GraphModel

        func makeCoordinator(converter: CoordinateSpaceConverter) -> Together { Together() }

        func makeUIGestureRecognizer(context: Context) -> UIPinchGestureRecognizer {
            let recognizer = UIPinchGestureRecognizer()
            recognizer.delegate = context.coordinator
            return recognizer
        }

        func handleUIGestureRecognizerAction(_ recognizer: UIPinchGestureRecognizer, context: Context) {
            let scale = recognizer.scale
            recognizer.scale = 1
            guard recognizer.state == .changed, recognizer.numberOfTouches == 2 else { return }
            model.zoom(by: scale, about: context.converter.localLocation)
        }
    }

    /// Lets the drag and the pinch go on at once, and neither with any other
    /// gesture.
    private final class Together: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizer(
            _ recognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
        ) -> Bool {
            other.delegate is Self
        }
    }
#endif
