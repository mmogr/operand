import EngineInterface
import ExpressionCore
import Plotting

/// A point marked on the graph, as a view draws it and says it: a root, a
/// turning point, or where two curves meet.
public struct GraphPoint: Identifiable, Hashable, Sendable {
    /// Which point it is: the same as its coordinates take their exact forms,
    /// and as the window moves.
    public struct Identity: Hashable, Sendable {
        // periphery:ignore - an id is only compared, which Hashable does
        let marked: MarkedPoint.Identity
    }

    /// One coordinate, as an answer is shown: its exact form first, if there
    /// is one, with its decimal after it, and otherwise the decimal alone,
    /// marked approximate.
    public struct Coordinate: Hashable, Sendable {
        /// What it is of: the curve's own name, as `t`, or y.
        public let name: Name
        public let value: EngineResult
    }

    public let id: Identity
    /// One, or a root and a turning point.
    public let kinds: Set<CurvePoint.Kind>
    /// The curves it is on, by `PlottedCurve.id`: two where they meet.
    public let curves: [Int]
    /// Where it is drawn, and nothing more: no coordinate is read from it.
    public let place: Curve.Point
    public let across: Coordinate
    /// `nil` where the height is not known, which is never said to be 0.
    public let height: Coordinate?

    /// What it is, in words: "Root", "Root and minimum", "Intersection".
    public var title: String {
        CurvePoint.Kind.words(kinds)
    }
}

extension CurvePoint.Kind {
    /// "Root", "Root and minimum", "Root, minimum and intersection".
    static func words(_ kinds: Set<Self>) -> String {
        let words = allCases.filter(kinds.contains).map(\.word)
        let last = words.suffix(2).joined(separator: " and ")
        let whole = (words.dropLast(2) + [last]).joined(separator: ", ")
        return whole.prefix(1).uppercased() + whole.dropFirst()
    }

    private var word: String {
        switch self {
        case .root: "root"
        case .minimum: "minimum"
        case .maximum: "maximum"
        case .intersection: "intersection"
        }
    }
}

extension GraphPoint {
    /// The point the engine gave, on curves over `name`. One of a curve whose
    /// own height is an approximate answer has no exact coordinate
    /// (`PlottedCurve.Height.isApproximate`).
    init(_ point: MarkedPoint, on curves: [Int], over name: Name, isApproximate: Bool) {
        let value: (EngineResult) -> EngineResult = { isApproximate ? $0.approximate : $0 }
        id = Identity(marked: point.id)
        kinds = point.kinds
        self.curves = curves
        place = point.place
        across = Coordinate(name: name, value: value(point.across))
        height = point.height.map { Coordinate(name: Self.upward, value: value($0)) }
    }

    /// The name of the vertical axis.
    private static let upward: Name = {
        guard let name = Name("y") else { preconditionFailure("y is a name") }
        return name
    }()
}

extension EngineResult {
    /// The result with none of its forms said to be exact: its decimal alone,
    /// if it has one.
    fileprivate var approximate: Self {
        guard let form = forms.first(where: \.isApproximate) ?? forms.first else { return self }
        return Self(.init(form.expression, isApproximate: true), check: check)
    }
}
