/// How a curve moves on its way in to a place where it may break, on each
/// side of it.
struct Approach {
    private var left = Moves()
    private var right = Moves()

    /// The moves along one side.
    private struct Moves {
        /// The moves up and the moves down, each summed.
        var rise = 0.0
        var fall = 0.0
        /// The move nearest the place: above 0 if up, and 0 if the curve lies
        /// level there.
        var nearest = 0.0

        mutating func add(_ moves: [Double]) {
            for move in moves { if move > 0 { rise += move } else { fall -= move } }
        }
    }

    /// The approach along `before`, which ends at the place's left end, and
    /// `after`, which starts at its right.
    init(from before: some Sequence<Sample>, to after: some Sequence<Sample>) {
        add(before, after)
    }

    /// The approach once a place that `samples` lie across is narrowed to the
    /// samples from index `start` to index `end`.
    func narrowed(_ samples: [Sample], from start: Int, to end: Int) -> Self {
        var next = self
        next.add(samples[...start], samples[end...])
        return next
    }

    private mutating func add(_ before: some Sequence<Sample>, _ after: some Sequence<Sample>) {
        let (inward, outward) = (Self.moves(before), Self.moves(after))
        left.add(inward)
        right.add(outward)
        left.nearest = inward.last ?? left.nearest
        right.nearest = outward.first ?? right.nearest
    }

    private static func moves(_ samples: some Sequence<Sample>) -> [Double] {
        let heights = samples.compactMap(\.height)
        return zip(heights, heights.dropFirst()).map { $1 - $0 }
    }

    /// Whether a move of `change` across the place goes against the curve on
    /// both sides, or on one with the other level: down, up, down, as across
    /// the pole of 1/x. A curve seen well enough turns at one place at a time.
    func isReversed(by change: Double) -> Bool {
        let (before, after) = (left.nearest * change.sign.factor, right.nearest * change.sign.factor)
        return max(before, after) <= 0 && min(before, after) < 0
    }

    /// Whether neither side turned back by more than an eighth of `change`.
    /// Close to a jump or a pole a curve goes one way, or lies level; one that
    /// keeps turning back is a wave too fast for its samples.
    func isDirect(for change: Double) -> Bool {
        max(min(left.rise, left.fall), min(right.rise, right.fall)) <= abs(change) / 8
    }
}

extension FloatingPointSign {
    fileprivate var factor: Double {
        self == .minus ? -1 : 1
    }
}
