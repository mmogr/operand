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
    /// that also moves keeps the places under the fingers there. It says that a
    /// drag has moved by nothing as it begins, however far the finger is by the time
    /// the app is told of it, so what one finger did before is counted from where it
    /// went down.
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
            if recognizer.state == .began, recognizer.numberOfTouches == 1, let down = context.coordinator.down {
                let place = recognizer.location(in: view)
                model.beginPan(by: CGSize(width: place.x - down.x, height: place.y - down.y))
            } else {
                model.pan(by: CGSize(width: moved.x, height: moved.y))
            }
        }
    }

    /// A pinch of two fingers scales the window about the place between
    /// them. Three are the system's copy and paste, and are let be. As it begins
    /// it has a scale already where the app is told of it late.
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
            let isPinched = recognizer.state == .began || recognizer.state == .changed
            guard isPinched, recognizer.numberOfTouches == 2 else { return }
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
    /// gesture, and keeps where a finger that is alone on the graph went down.
    private final class Together: NSObject, UIGestureRecognizerDelegate {
        private weak var finger: UITouch?
        private(set) var down: CGPoint?

        /// A finger goes down on the graph.
        ///
        /// In a debug build the app is then held up for as many seconds as
        /// `OPERAND_HELD_UP` says in its environment, as it is by one on the lines.
        func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            let isAlone = finger.map { $0 === touch || $0.phase == .ended || $0.phase == .cancelled } ?? true
            (finger, down) = (touch, isAlone ? touch.location(in: recognizer.view) : nil)
            #if DEBUG
                let held = ProcessInfo.processInfo.environment["OPERAND_HELD_UP"].flatMap(Double.init)
                if let held, recognizer is UIPanGestureRecognizer { Thread.sleep(forTimeInterval: held) }
            #endif
            return true
        }

        func gestureRecognizer(
            _ recognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
        ) -> Bool {
            other.delegate is Self
        }
    }
#endif
