import EngineInterface
import ExpressionCore
import Plotting

/// A place on the graph with everything marked there: one dot, and one label.
/// Its points have the same coordinates, each exact and equal to the others',
/// as the origin is a root of x² and of x and where the two meet. Two points
/// whose decimals only look the same are not shown to be one, and are two
/// places.
public struct MarkedPlace: Identifiable, Hashable, Sendable {
    /// Never none.
    public private(set) var points: [GraphPoint]

    /// One of the points, for the coordinates, which are those of all.
    public var point: GraphPoint { points[0] }
    public var id: GraphPoint.ID { point.id }

    /// All that is so at the place, of one curve or another.
    var kinds: Set<CurvePoint.Kind> { points.reduce(into: []) { $0.formUnion($1.kinds) } }

    /// Everything the place is, in words: "Root and minimum", "Root, minimum
    /// and intersection".
    public var title: String { CurvePoint.Kind.words(kinds) }

    /// The curves through the place that a point there is on, by
    /// `PlottedCurve.id`.
    var curves: [Int] {
        var seen: Set<Int> = []
        return points.flatMap(\.curves).filter { seen.insert($0).inserted }
    }

    /// What the place is of the curve alone, as "Root and minimum"; `nil` where
    /// it only meets another there.
    func words(of curve: Int) -> String? {
        let kinds = points.filter { $0.curves == [curve] }.reduce(into: Set()) { $0.formUnion($1.kinds) }
        return kinds.isEmpty ? nil : CurvePoint.Kind.words(kinds)
    }

    /// The places of `points`, in the order of the first point of each.
    static func places(of points: [GraphPoint]) -> [Self] {
        var places: [Self] = []
        var known: [Coordinates: Int] = [:]
        for point in points {
            let coordinates = Coordinates(point)
            if let index = coordinates.flatMap({ known[$0] }) {
                places[index].points.append(point)
            } else {
                if let coordinates { known[coordinates] = places.count }
                places.append(Self(points: [point]))
            }
        }
        return places
    }
}

/// Where a point is shown to be: both its coordinates, exact.
private struct Coordinates: Hashable {
    /// Two are equal only where the numbers are. Numbers not written the same
    /// way, as √8 and 2√2, are not found to be.
    enum Exact: Hashable {
        case rational(Fraction)
        case other(Structure)
    }

    // periphery:ignore - all three are only compared, which Hashable does
    let name: Name
    // periphery:ignore - as above
    let across: Exact
    // periphery:ignore - as above
    let height: Exact

    /// `nil` unless both are exact.
    init?(_ point: GraphPoint) {
        guard let across = Self.exact(point.across), let height = point.height.flatMap(Self.exact) else { return nil }
        (name, self.across, self.height) = (point.across.name, across, height)
    }

    private static func exact(_ coordinate: GraphPoint.Coordinate) -> Exact? {
        guard let form = coordinate.value.forms.first, !form.isApproximate else { return nil }
        guard let number = try? form.expression.exactValue() else { return .other(form.expression) }
        return .rational(number)
    }
}
