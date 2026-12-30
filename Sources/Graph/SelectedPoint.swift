import SwiftUI

/// The label of the place selected on the graph, over the graph: `label`
/// beside it, inside the graph's edges, clear of its dot and of a finger that
/// traces, and over as few other dots as can be, for which it can be given less
/// room than it would like. It takes the touches on it,
/// and the graph has those beside it. There is none while the place is outside
/// the window.
public struct SelectedPoint<Label: View>: View {
    private let model: GraphModel
    private let label: (MarkedPlace, [PlacedCurve]) -> Label

    /// `label` is given the place, and the curves marked there.
    public init(_ model: GraphModel, @ViewBuilder label: @escaping (MarkedPlace, [PlacedCurve]) -> Label) {
        self.model = model
        self.label = label
    }

    public var body: some View {
        if let dot = model.selectedPlace, let place = model.position(of: dot.point) {
            let others = model.dots.filter { $0.id != dot.id }.compactMap { model.position(of: $0.point) }
            BesideFinger(finger: model.trace?.finger, point: place, others: others, givesWay: true) {
                // The point selected, and not the place, which changes as
                // points are shown to be at one: the label is the same one then.
                label(dot, model.curves(at: dot)).id(model.selection)
                    .accessibilityAction(.escape) { model.clearSelection() }
            }
        }
    }
}

/// A curve with something marked at a place: how it is drawn, and what the
/// place is of it alone, as "Root and minimum", or `nil` where it only meets
/// another there.
public struct PlacedCurve: Identifiable, Hashable, Sendable {
    /// The curve's own, `PlottedCurve.id`.
    public let id: Int
    public let style: CurveStyle
    public let words: String?

    public init(id: Int, style: CurveStyle, words: String?) {
        (self.id, self.style, self.words) = (id, style, words)
    }
}

extension GraphModel {
    /// The curves marked at the place, in the order of its points.
    func curves(at dot: MarkedPlace) -> [PlacedCurve] {
        dot.curves.compactMap { id in
            curves.first { $0.id == id }.map { PlacedCurve(id: id, style: $0.style, words: dot.words(of: id)) }
        }
    }
}
