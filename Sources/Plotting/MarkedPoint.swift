import EngineInterface
import ExpressionCore

/// A point marked on a curve: where it is 0, where it turns, or where another
/// meets it. The engine proves there is one, and gives its coordinates as results.
public struct MarkedPoint: Identifiable, Hashable, Sendable {
    /// Which point it is: the same as its coordinates change from decimals to
    /// their exact forms, and as the window moves.
    public struct Identity: Hashable, Sendable {
        // periphery:ignore - an id is only compared, which Hashable does
        let curves: [RequestOwner]
        // periphery:ignore - likewise
        let across: EngineResult
        // periphery:ignore - likewise
        /// The height too of a solution of a system, as two may be as far across.
        var height: EngineResult?
    }

    public let id: Identity
    /// One, or two: a root may be a turning point too.
    public let kinds: Set<CurvePoint.Kind>
    /// How far across it is: its exact form with its decimal after it, or
    /// until there is one, and if there is none, the decimal alone.
    public let across: EngineResult
    /// Its height, likewise; `nil` where the engine cannot tell it from 0 and
    /// does not show that it is 0.
    public let height: EngineResult?
    /// Where it is drawn, and nothing more: no result is read from it.
    public let place: Curve.Point
    /// The curves it is on.
    public let curves: [RequestOwner]

    /// A point the engine gave of `curves`, drawn at `place`.
    init(_ point: CurvePoint, on curves: [RequestOwner], at place: Curve.Point) {
        id = Identity(curves: curves, across: point.across)
        kinds = point.kinds
        across = point.across
        height = point.height
        self.place = place
        self.curves = curves
    }

    /// A solution of the system whose rows have the `curves`, drawn at `place`.
    init(across: EngineResult, height: EngineResult, on curves: [RequestOwner], at place: Curve.Point) {
        id = Identity(curves: curves, across: across, height: height)
        kinds = [.intersection]
        self.across = across
        self.height = height
        self.place = place
        self.curves = curves
    }

    private init(_ point: Self, kinds: Set<CurvePoint.Kind>, across: EngineResult, height: EngineResult?) {
        id = point.id
        self.kinds = kinds
        self.across = across
        self.height = height
        place = point.place
        curves = point.curves
    }

    /// Whether the engine may have an exact form of it that it has not given.
    func isUnsolved(_ solving: PointsRequest.Solving) -> Bool {
        across.forms.first?.isApproximate == true && kinds.contains(where: solving.kinds.contains)
    }

    /// The point with the exact coordinates `solved` has, if it is the same
    /// point: it was given as exact, it is of the same kind, and its decimals
    /// are these ones to more digits than are shown. `nil` otherwise.
    func solved(as solved: CurvePoint, _ solving: PointsRequest.Solving) -> Self? {
        guard solved.across.forms.first?.isApproximate == false, let old = across.value, let new = solved.across.value,
            Self.agree(old, new), kinds.intersection(solving.kinds) == solved.kinds.intersection(solving.kinds)
        else { return nil }
        guard let height else {
            // Shown to be 0, or not known still.
            let isZero = solved.height?.value == 0 && !solved.kinds.isDisjoint(with: [.root, .intersection])
            return Self(
                self, kinds: isZero ? kinds.union(solved.kinds) : kinds, across: solved.across,
                height: isZero ? solved.height : nil)
        }
        guard let known = height.value, let found = solved.height?.value, Self.agree(known, found) else { return nil }
        return Self(self, kinds: kinds, across: solved.across, height: solved.height)
    }

    private static func agree(_ first: Double, _ second: Double) -> Bool {
        abs(first - second) <= 1e-14 * abs(first)
    }
}

extension PointsRequest.Solving {
    /// The kinds of the points it is for.
    fileprivate var kinds: Set<CurvePoint.Kind> { self == .roots ? [.root, .intersection] : [.minimum, .maximum] }
}

extension EngineResult {
    /// The double nearest a coordinate, for a comparison or to draw it at:
    /// that of its decimal, or of the rational number it is. `nil` past the
    /// doubles, and for a form that is neither.
    var value: Double? {
        forms.lazy.compactMap { $0.expression.number }.first
    }
}

extension Structure {
    fileprivate var number: Double? {
        let value: Double?
        switch self {
        case .whole(let whole): value = Double(whole.text)
        case .decimal(let unscaled, let scale): value = Double("\(unscaled.text)e\(-scale)")
        case .operation(.div, let parts) where parts.count == 2:
            guard case .whole = parts[0], case .whole = parts[1], let over = parts[0].number,
                let under = parts[1].number
            else { return nil }
            value = over / under
        default: value = nil
        }
        return value.flatMap { $0.isFinite ? $0 : nil }
    }
}
