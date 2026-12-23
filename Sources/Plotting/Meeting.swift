import EngineInterface
import ExpressionCore

/// Where two curves meet, as far as the engine shows it. Neither the points
/// nor the stretches are said to be all there are.
public struct Meeting: Hashable, Sendable {
    /// The points both curves are on, from left to right, each of the kind
    /// `.intersection` and with both in its `curves`.
    public let points: [MarkedPoint]
    /// Spans of the variable, in order, all along which the two are shown to
    /// be the same wherever they have a value, and no point is marked: the
    /// whole of the window, or near it, for one curve written in two ways.
    /// Each ends at a sample, so may stop short by a little.
    public let same: [Range<Double>]
}

extension MarkedPoints {
    /// Finds where the curves of `first` and `second` meet in the window of
    /// `first`, whose owners are `curves`, and gives it to `update` as `mark`
    /// gives points: at once, and again as points have their exact forms or
    /// two curves not written alike are shown to be the same.
    ///
    /// It samples the difference of the two to find where to look. It asks as
    /// `pair`, an owner that is no curve's and the same each time for the same
    /// two: a later call for it supersedes this one, and a sampling of either
    /// curve does not. So cancel the task when either changes. What the two
    /// cannot be marked on throws `.failed(.cannotBeMarked)`.
    public func meet(
        _ first: Subject, _ second: Subject, of curves: [RequestOwner], as pair: RequestOwner,
        update: @Sendable (Meeting) async -> Void
    ) async throws(EngineError) {
        let other = second.expression.renaming(second.variable, to: first.variable)
        let question = Question(subject: first, meeting: other)
        if let known = finished(question, for: pair) { return await update(Meeting(known)) }
        let less = Structure.operation(.mul, [.whole(WholeNumber(digits: "1", isNegative: true)!), other])
        let difference = Structure.operation(.add, [first.expression, less])
        let upward = first.window.upward
        let height = upward.upperBound - upward.lowerBound
        guard let whole = first.window.about(zeroBy: height / 2), let near = first.window.about(zeroBy: height / 32)
        else { return await update(Meeting(points: [], same: [])) }
        let sampler = await queue.sampler(of: difference, over: first.variable, for: pair)
        let curve = try await Curve.sampled(in: whole, by: sampler)
        // As near as two curves are drawn as one, and no nearer than doubles
        // of such heights are worked out.
        let level = max(height * 1e-10, upward.reach * 1e-13)
        let places = curve.meetingPlaces(in: near, level: level)
        try await look(for: Marked(owner: pair, question: question, curves: curves), in: places) {
            await update(Meeting($0))
        }
    }
}

extension Meeting {
    fileprivate init(_ found: MarkedPoints.Marked) {
        self.init(points: found.points, same: found.same.sorted { $0.lowerBound < $1.lowerBound })
    }
}

extension ClosedRange<Double> {
    /// The size of the end further from 0.
    fileprivate var reach: Double { Swift.max(abs(lowerBound), abs(upperBound)) }
}

extension PlotWindow {
    /// The window over the same span of x and the heights from `-half` to
    /// `half`.
    fileprivate func about(zeroBy half: Double) -> Self? { Self(across: across, upward: -half...half) }
}

extension Curve {
    /// Where the curve, the difference of two, may be 0: its places, and each
    /// stretch of samples along which it is no more than `level` from 0, less
    /// the first and the last of them, as a place of its own.
    func meetingPlaces(in window: PlotWindow, level: Double) -> MarkedPoints.Places {
        var stretches: [Range<Double>] = []
        for run in runs {
            let pieces = run.split { abs($0.height) > level }
            stretches += pieces.filter { $0.count > 4 }.map { piece in
                piece[piece.startIndex + 1].across..<piece[piece.endIndex - 2].across
            }
        }
        let others = places(in: window).filter { place in !stretches.contains { $0.overlaps(place) } }
        return MarkedPoints.Places(
            all: (others + stretches).sorted { $0.lowerBound < $1.lowerBound }, stretches: Set(stretches))
    }
}

extension Structure {
    /// The structure with one name in place of another.
    fileprivate func renaming(_ old: Name, to new: Name) -> Self {
        switch self {
        case .name(let name): name == old ? .name(new) : self
        case .operation(let head, let parts): .operation(head, parts.map { $0.renaming(old, to: new) })
        case .function(let name, let parts): .function(name, parts.map { $0.renaming(old, to: new) })
        case .matrix(let rows): .matrix(rows.map { $0.map { $0.renaming(old, to: new) } })
        case .whole, .decimal, .constant: self
        }
    }
}
