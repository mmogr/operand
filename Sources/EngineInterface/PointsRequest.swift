import ExpressionCore

/// What the engine is asked for to mark points on a curve: where
/// `expression` is 0 and where it turns, for `variable` in each of `places`.
/// A place is a span to look in, as one across which the curve's heights
/// change sign, and holds a point from its lower bound up to, and not at, its
/// upper. Every other name in the expression must have its value put in
/// already.
///
/// The engine gives a point only where it proves there is one
/// (`bridge/points.py`), so a place that gives none may still have one. An
/// expression with a part the engine proves nothing of, as gamma, or too
/// large a one, is said by `Sentence.cannotBeMarked`.
///
/// A request with a `solving` asks for the exact forms of the points of one
/// kind that an earlier request gave as decimals, in the places it gave them
/// in. The engine solves for them (`bridge/solved.py`), which may take as long
/// as solve does. It gives each point it proves in those places again, exact
/// where it has such a form and otherwise as before.
///
/// A request with a `meeting` asks instead where that curve and the one of
/// `expression` meet (`bridge/meets.py`), at the height of both, and in which
/// of the places the two are the same all along (`FoundPoints.same`). Both are
/// over `variable`. The points it may ask the exact forms of are the `roots` of
/// the difference, and it is then that two curves not written alike may be
/// shown to be the same.
///
/// It is encoded as `EngineCoding` documents.
public struct PointsRequest: Hashable, Sendable {
    /// The points whose exact forms are asked for.
    public enum Solving: String, Hashable, Sendable, CaseIterable {
        case roots
        /// The turning points.
        case turns
    }

    /// The most places one request may ask for.
    public static let maximumPlaces = 64

    public let expression: Structure
    /// The curve `expression` may meet; `nil` for the points of its own.
    public let meeting: Structure?
    public let variable: Name
    /// In order, none of them overlapping.
    public let places: [Range<Double>]
    /// `nil` for the points themselves, of every kind.
    public let solving: Solving?

    public init(
        _ expression: Structure, meeting: Structure? = nil, of variable: Name, in places: [Range<Double>],
        solving: Solving? = nil
    ) {
        self.expression = expression
        self.meeting = meeting
        self.variable = variable
        self.places = places
        self.solving = solving
    }

    /// The request in its encoded form, or why it has none: too many places,
    /// one that is empty or not finite, or two that overlap or are out of
    /// order.
    public func encoded() throws(EngineCodingError) -> [UInt8] {
        guard places.count <= Self.maximumPlaces,
            places.allSatisfy({ !$0.isEmpty && $0.lowerBound.isFinite && $0.upperBound.isFinite }),
            zip(places, places.dropFirst()).allSatisfy({ $0.upperBound <= $1.lowerBound })
        else { throw .placesDoNotFit }
        var bytes = Array(#"{"version":\#(EngineCoding.version),"points":"#.utf8)
        bytes += try EngineRequest.expression(expression)
        if let meeting { bytes += Array(#","meets":"#.utf8) + (try EngineRequest.expression(meeting)) }
        let spans = places.map { "[\($0.lowerBound),\($0.upperBound)]" }.joined(separator: ",")
        bytes += Array(#","variable":"\#(variable.text)","places":[\#(spans)]"#.utf8)
        bytes += Array((solving.map { #","solved":"\#($0.rawValue)"}"# } ?? "}").utf8)
        guard bytes.count <= EngineCoding.maximumEncodedBytes else { throw .tooManyBytes(bytes.count) }
        return bytes
    }
}

/// A point the engine proves is on a curve.
public struct CurvePoint: Hashable, Sendable {
    /// What a point is. The raw value is how the encoded form writes it.
    public enum Kind: String, Hashable, Sendable, CaseIterable {
        /// The curve is exactly 0 there: it crosses the axis, touches it, or
        /// ends on it.
        case root
        /// The curve falls before it and rises after it, though it may have
        /// a corner there.
        case minimum
        /// The curve rises before it and falls after it.
        case maximum
        /// The two curves asked of are both there. It is of no other kind.
        case intersection
    }

    /// One or two of them: a root may be a turning point too.
    public let kinds: Set<Kind>
    /// Where it is along the variable's axis: exact, or a decimal of 30 digits
    /// marked approximate. An exact one is a rational number, or, for a
    /// request for exact forms (`Solving`), may be another, as √2, with its
    /// decimal after it.
    public let across: EngineResult
    /// Its height, exact or as `across` is; `nil` where the engine does not
    /// know it to so many digits, as at a turning point whose height cannot
    /// be told from 0 and is not shown to be 0. A root's is 0.
    public let height: EngineResult?

    public init(_ kinds: Set<Kind>, across: EngineResult, height: EngineResult?) {
        self.kinds = kinds
        self.across = across
        self.height = height
    }
}

/// What the engine found in the places of a request.
public struct FoundPoints: Hashable, Sendable {
    /// From the least along the axis to the greatest.
    public let points: [CurvePoint]
    /// How many of the places, from the first, the engine looked in before
    /// it stopped to let another request in: at least one, if any were
    /// asked for. The rest are for another request.
    public let looked: Int
    /// Which of the places looked in, by number, the two curves are shown to
    /// be the same all along, wherever they have a value: none for one curve.
    public let same: [Int]

    public init(_ points: [CurvePoint], looked: Int, same: [Int] = []) {
        self.points = points
        self.looked = looked
        self.same = same
    }
}

/// What the engine replies to a request for points.
public enum PointsReply: Hashable, Sendable {
    case found(FoundPoints)
    case failed(Sentence)

    /// The reply `bytes` encode, or why there is none.
    public init(encoded bytes: [UInt8]) throws(EngineCodingError) {
        var reader = try EnvelopeReader(bytes)
        try reader.version()
        try reader.expect(",")
        if reader.take(#""failed":"#) {
            let key = try reader.string()
            try reader.end()
            self = .failed(Sentence(key: key))
            return
        }
        try reader.expect(#""looked":"#)
        let looked = try reader.whole()
        let start = reader.position
        var same: [Int] = []
        if reader.take(#","same":"#) {
            same = try reader.list(allowsNone: true) { reader throws(EngineCodingError) in try reader.whole() }
        }
        guard same.allSatisfy({ (0..<looked).contains($0) }) else { throw .unreadable(start) }
        try reader.expect(#","points":"#)
        let points = try reader.list(allowsNone: true) { reader throws(EngineCodingError) in try reader.point() }
        try reader.end()
        self = .found(FoundPoints(points, looked: looked, same: same))
    }
}

extension EnvelopeReader {
    fileprivate mutating func point() throws(EngineCodingError) -> CurvePoint {
        try expect(#"{"kinds":"#)
        let start = position
        let kinds = try list(allowsNone: false) { reader throws(EngineCodingError) in
            guard let kind = CurvePoint.Kind(rawValue: try reader.string()) else { throw .unreadable(start) }
            return kind
        }
        try expect(#","across":"#)
        let across = try coordinate()
        try expect(#","height":"#)
        let height = take("null") ? nil : try coordinate()
        try expect("}")
        return CurvePoint(Set(kinds), across: across, height: height)
    }

    /// A coordinate is a number, so none of its forms is a relation, or anything else that
    /// the label and the line it is taken to have no way to write.
    private mutating func coordinate() throws(EngineCodingError) -> EngineResult {
        try expect("{")
        let start = position
        let forms = try forms(ofAnAnswer: false)
        guard forms.allSatisfy({ $0.expression.isAValue(withNumbers: false) }) else { throw .unreadable(start) }
        try expect(#","checked":"#)
        let check = try check()
        try expect("}")
        return EngineResult(forms[0], otherForms: Array(forms.dropFirst()), check: check)
    }
}
