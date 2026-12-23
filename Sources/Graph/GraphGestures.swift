import SwiftUI

extension View {
    /// The drag and the pinch of a graph, and the press held that traces a
    /// curve, on this view alone, so a touch on the worksheet beside it is
    /// never the graph's.
    func graphGestures(_ model: GraphModel) -> some View {
        #if os(iOS)
            gesture(PanGesture(model: model)).gesture(PinchGesture(model: model)).gesture(TraceGesture(model: model))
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

    /// A finger held still on or near a curve, and where it goes after. UIKit's
    /// recogniser fails as soon as the finger moves before it is held, or when
    /// no curve is near it, so the drag has the touch.
    private struct TraceGesture: UIGestureRecognizerRepresentable {
        let model: GraphModel

        func makeCoordinator(converter: CoordinateSpaceConverter) -> NearACurve {
            NearACurve(model: model, converter: converter)
        }

        func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
            let recognizer = UILongPressGestureRecognizer()
            recognizer.minimumPressDuration = 0.4
            recognizer.delegate = context.coordinator
            return recognizer
        }

        func handleUIGestureRecognizerAction(_ recognizer: UILongPressGestureRecognizer, context: Context) {
            let place = context.converter.localLocation
            switch recognizer.state {
            case .began: model.trace(from: place)
            case .changed: model.trace(to: place)
            default: model.leaveTrace()
            }
        }
    }

    /// Lets a press be held only near a curve, and tells the graph of each
    /// finger put down on it.
    private final class NearACurve: NSObject, UIGestureRecognizerDelegate {
        private let model: GraphModel
        private let converter: UIGestureRecognizerRepresentableCoordinateSpaceConverter

        init(model: GraphModel, converter: UIGestureRecognizerRepresentableCoordinateSpaceConverter) {
            self.model = model
            self.converter = converter
        }

        func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            model.touch()
            return true
        }

        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            model.curve(near: converter.localLocation) != nil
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
