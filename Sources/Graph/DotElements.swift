import EngineInterface
import ExpressionCore
import Plotting
import SwiftUI

/// An element for VoiceOver on each dot in the window, seen by no one: what
/// is marked there and where along the axis. A double tap on it selects the
/// place, as a tap on the dot does. Places at one spot, which share a dot,
/// each have their own.
struct DotElements: View {
    let model: GraphModel

    var body: some View {
        let selected = model.selectedPlace?.id
        ForEach(model.spots.flatMap(\.places)) { dot in
            if let place = model.position(of: dot.point) {
                Color.clear
                    .frame(width: TracedCurves.side, height: TracedCurves.side)
                    .accessibilityElement()
                    .accessibilityLabel(Text(Self.spoken(dot)))
                    .accessibilityAddTraits(selected == dot.id ? [.isButton, .isSelected] : .isButton)
                    .accessibilityAction { model.select(dot.id) }
                    .position(TracedCurves.middle(near: place, in: model.size ?? .zero))
            }
        }
        .allowsHitTesting(false)
    }

    /// "Root, x approximately 1.414213562", or "Root" where its place has no
    /// decimal.
    static func spoken(_ dot: MarkedPlace) -> String {
        let point = dot.point
        for form in point.across.value.forms.reversed() {
            guard let number = try? form.expression.exactValue() else { continue }
            let decimal = DecimalForm(number)
            let mark = form.isApproximate || decimal.isApproximate ? "approximately " : ""
            return "\(dot.title), \(point.across.name.text) \(mark)\(DecimalText(decimal).spoken)"
        }
        return dot.title
    }
}
