import ExpressionCore

/// What the engine is asked for to draw a curve: the height of `expression`
/// at each of `points`, which are values of `variable`, with every other
/// name in it the number `values` gives it. With `upward` it is asked for
/// its value at places in the plane instead: a second name, and that name's
/// value at each of the points. The engine makes functions of
/// the expression afresh for each request, and calls them for each point
/// (`bridge/sample.py`); an expression it cannot is said by
/// `Sentence.cannotBeSampled`.
///
/// The heights are doubles, for drawing alone. They are asked for and given
/// in types of their own, so no height can be taken for a result, which holds
/// structures (`EngineResult`).
///
/// It is encoded as `EngineCoding` documents, with the values in the order of
/// their names' letters.
public struct HeightsRequest: Hashable, Sendable {
    /// The most points one request may ask for.
    public static let maximumPoints = 2_000
    /// The most nodes an expression may have times the places in the plane one
    /// request may ask for its value at (`MAXIMUM_PLANE_WORK`).
    private static let maximumPlaneWork = 400_000
    /// The most nodes an expression may have to be sampled at `maximumPoints`
    /// points of one variable. A request for `maximumPlaces` of one of more is
    /// refused too, so no pass over the plane has a drawing of it.
    private static let maximumNodes = 1_000

    /// The most places in the plane to ask for in one request for the value of
    /// `expression`.
    public static func maximumPlaces(of expression: Structure) -> Int {
        min(maximumPoints, maximumPlaneWork / min(expression.nodeCount, maximumNodes))
    }

    public let expression: Structure
    public let variable: Name
    public let values: [Name: Double]
    public let points: [Double]
    public let upward: Rises?

    /// A second name, and its value at each point of the request.
    public struct Rises: Hashable, Sendable {
        public let variable: Name
        public let values: [Double]

        public init(of variable: Name, _ values: [Double]) {
            self.variable = variable
            self.values = values
        }
    }

    /// A request for heights; a value given to `variable` itself, or to the
    /// name of `upward`, is left out.
    public init(
        _ expression: Structure, of variable: Name, values: [Name: Double] = [:], at points: [Double],
        upward: Rises? = nil
    ) {
        self.expression = expression
        self.variable = variable
        self.values = values.filter { $0.key != variable && $0.key != upward?.variable }
        self.points = points
        self.upward = upward
    }

    /// The request in its encoded form, or why it has none.
    public func encoded() throws(EngineCodingError) -> [UInt8] {
        guard points.count <= Self.maximumPoints, points.allSatisfy(\.isFinite), values.values.allSatisfy(\.isFinite)
        else { throw .pointsDoNotFit }
        if let upward {
            guard upward.variable != variable, upward.values.count == points.count,
                upward.values.allSatisfy(\.isFinite)
            else { throw .pointsDoNotFit }
        }
        let named = values.sorted { $0.key.text < $1.key.text }.map { #"["\#($0.key.text)",\#($0.value)]"# }
        var bytes = Array(#"{"version":\#(EngineCoding.version),"sample":"#.utf8)
        bytes += try EngineRequest.expression(expression)
        bytes += Array(#","variable":"\#(variable.text)","values":[\#(named.joined(separator: ","))]"#.utf8)
        bytes += Array(#","points":[\#(Self.list(points))]"#.utf8)
        if let upward {
            bytes += Array(#","upward":"\#(upward.variable.text)","rises":[\#(Self.list(upward.values))]"#.utf8)
        }
        bytes.append(UInt8(ascii: "}"))
        guard bytes.count <= EngineCoding.maximumEncodedBytes else { throw .tooManyBytes(bytes.count) }
        return bytes
    }

    private static func list(_ numbers: [Double]) -> String {
        numbers.map(\.description).joined(separator: ",")
    }
}

/// What the engine replies to a request for heights.
public enum HeightsReply: Hashable, Sendable {
    /// One for each point, in order: finite, or `nil` where the expression
    /// has no real value.
    case heights([Double?])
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
        try reader.expect(#""heights":"#)
        let heights = try reader.list(allowsNone: true) { reader throws(EngineCodingError) -> Double? in
            if reader.take("null") { return nil }
            return try reader.double()
        }
        try reader.end()
        self = .heights(heights)
    }
}
