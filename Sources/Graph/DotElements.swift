import EngineInterface
import ExpressionCore
import Plotting
import SwiftUI

/// An element for VoiceOver on each dot in the window, seen by no one: what
/// is marked there and where along the axis. A double tap on it selects the
/// place, as a tap on the dot does. Places at one spot, which share a dot,
/// each have their own. They are read from left to right, before the curves.
struct DotElements: View {
    let model: GraphModel

    var body: some View {
        let selected = model.selectedPlace?.id
        let dots = Self.across(model.spots)
        ForEach(Array(dots.enumerated()), id: \.element.id) { index, dot in
            if let place = model.position(of: dot.point) {
                Color.clear
                    .frame(width: TracedCurves.side, height: TracedCurves.side)
                    .accessibilityElement()
                    .accessibilityLabel(Text(Self.spoken(dot)))
                    .accessibilityAddTraits(selected == dot.id ? [.isButton, .isSelected] : .isButton)
                    .accessibilityAction { model.select(dot.id) }
                    .accessibilitySortPriority(1 + 1 / Double(index + 2))
                    .position(TracedCurves.middle(near: place, in: model.size ?? .zero))
            }
        }
        .allowsHitTesting(false)
    }

    /// The places of `spots` from left to right, wherever the one selected is among
    /// them.
    static func across(_ spots: [(places: [MarkedPlace], middle: CGPoint)]) -> [MarkedPlace] {
        spots.sorted { $0.middle.x < $1.middle.x }.flatMap(\.places)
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
