/// A line across which an expression changes sign, narrowed until it is known
/// for a root of it or for a break. Both ends always have a value, one below 0
/// and the other not.
///
/// As for a curve (`BreakSearch`), what the change between the ends does as
/// they close in tells the two apart: it shrinks with them at a root, holds at
/// a jump and grows at a pole. Where the expression is smooth, `proof` rounds
/// of two points do, about where a straight line would have it, or, once those
/// have missed it, about where the slope between them points. Anywhere else
/// each round divides the line into eighths.
struct PlaneNarrowing {
    enum Verdict {
        case root, pole
        /// A jump, somewhere with no value, or what is not known for a root.
        case gap
    }

    /// Two places along the line, and the values there, one below 0 and the
    /// other not.
    struct Turn {
        let low: Double
        let high: Double
        let values: (low: Double, high: Double)

        /// How far apart the values are, halved so that it is finite.
        var change: Double { abs(values.high / 2 - values.low / 2) }
    }

    static let maximumRounds = 10
    /// How narrow it is made, as a part of the line it started as.
    private static let finest = 0x1p-20
    /// How near 0 a value of a few binary digits is what rounding leaves of
    /// numbers near 1 that cancel, each right to within 2⁻⁵³.
    private static let rounding = 0x1p-44

    /// The ends, from 0 to 1 along the line, and the values there.
    private var ends: (low: Double, high: Double)
    private var values: (low: Double, high: Double)
    private(set) var verdict: Verdict?
    /// The widths it has had, each with the change across it, halved so that
    /// it is finite.
    private var history: [(width: Double, change: Double)]
    private var isSearching = false
    /// The rounds of two points that found it as smooth as they looked for.
    private var smooth = 0
    private let proof: Int
    private var rounds = 0
    /// The furthest from 0 it has been seen, halved so that it is finite.
    private var furthest = 0.0
    private var asked: [Double] = []
    /// Where the slope between two places that missed it points.
    private var guess: Double?
    /// The narrowest it can be, for the doubles there are along the line.
    private let narrowest: Double

    init(_ turn: Turn, narrowest: Double, proof: Int = 2) {
        ends = (turn.low, turn.high)
        values = turn.values
        self.proof = proof
        let width = turn.high - turn.low
        self.narrowest = max(Self.finest * width, narrowest)
        history = [(width, turn.change)]
    }

    /// Where the change is, along the line.
    var place: Double {
        let (low, high) = (abs(values.low / 2), abs(values.high / 2))
        let part = low / (low + high)
        return ends.low + (ends.high - ends.low) * (part.isFinite ? part : 0.5)
    }

    /// Where it is to be looked at next, from the low end to the high one:
    /// nowhere once it is known what it is.
    mutating func next() -> [Double] {
        guard verdict == nil else { return [] }
        let width = ends.high - ends.low
        if isSearching {
            asked = (1..<8).map { ends.low + width * Double($0) / 8 }
        } else {
            let place = guess ?? place
            asked = [max(place - width / 64, ends.low), min(place + width / 64, ends.high)]
                .filter { $0 > ends.low && $0 < ends.high }
        }
        return asked
    }

    /// Takes in the values at the places `next` gave.
    mutating func take(_ found: [Double?]) {
        rounds += 1
        furthest = found.compactMap(\.self).reduce(furthest) { max($0, abs($1 / 2)) }
        let places = [ends.low] + asked + [ends.high]
        let heights = [values.low] + found + [values.high]
        var closest: Turn?
        for index in 1..<places.count {
            guard let low = heights[index - 1], let high = heights[index], (low < 0) != (high < 0) else { continue }
            let turn = Turn(low: places[index - 1], high: places[index], values: (low, high))
            if closest.map({ turn.change < $0.change }) ?? true { closest = turn }
        }
        // It has no value somewhere between, so it is not known to pass
        // through 0.
        guard let closest else { return verdict = .gap }
        let old = (width: ends.high - ends.low, change: history.last?.change ?? 0)
        ends = (closest.low, closest.high)
        values = closest.values
        let width = ends.high - ends.low
        history.append((width, closest.change))
        if !isSearching, width <= old.width / 16, closest.change <= old.change / 8 {
            smooth += 1
            guess = nil
            if smooth == proof { verdict = .root }
        } else {
            smooth = 0
            let next = isSearching || guess != nil ? nil : slope(through: found)
            isSearching = isSearching ? closest.change > old.change / 2 : next == nil
            guess = next
        }
        if verdict == nil { settle() }
    }

    /// Where the line through the two places last asked for comes to 0, if
    /// that is between the ends.
    private func slope(through found: [Double?]) -> Double? {
        guard asked.count == 2, let low = found[0], let high = found[1] else { return nil }
        let place = asked[1] - (asked[1] - asked[0]) * (high / (high - low))
        return place > ends.low && place < ends.high ? place : nil
    }

    private static func isRounding(_ value: Double) -> Bool {
        value == 0 || abs(value) < rounding && value.significandWidth < 5
    }

    /// Ends the search if it can go no further, or if the change has grown as
    /// only a pole's does: beside one nothing else along the line is as far
    /// from 0. A curve that all but touches the line, and crosses it twice, has
    /// next to nothing at both ends and more between, so the change across the
    /// one it closes in on grows at first too.
    private mutating func settle() {
        guard let last = history.last, let first = history.first else { return }
        // Nothing is left of the change but the last places of what cancels, so
        // that it holds says nothing: it has shrunk as far as doubles show.
        if Self.isRounding(values.low), Self.isRounding(values.high),
            last.width <= first.width / 1_024 || last.width <= narrowest
        {
            return verdict = .root
        }
        if last.width <= first.width / 8, last.change >= first.change * 4, last.change >= furthest {
            return verdict = .pole
        }
        guard last.width <= narrowest || rounds >= Self.maximumRounds else { return }
        // A jump on a slope is told by the last of the narrowing, when the
        // slope adds no more to it.
        guard let earlier = history.last(where: { $0.width >= last.width * 64 }) else { return verdict = .gap }
        verdict = last.change <= earlier.change * 0.66 ? .root : .gap
    }
}

/// A line one end of which has no value, searched for where the values stop,
/// and for a change of sign between there and the end that has one.
struct PlaneDomainEnd {
    static let rounds = 3

    private(set) var turn: PlaneNarrowing.Turn?
    /// The last place that had a value, and what it was.
    private(set) var last: (place: Double, value: Double)
    private var end: Double

    /// `isFromLow` when the low end is the one with the value.
    init(value: Double, isFromLow: Bool) {
        last = (isFromLow ? 0 : 1, value)
        end = isFromLow ? 1 : 0
    }

    func next() -> [Double] {
        (1..<4).map { last.place + (end - last.place) * Double($0) / 4 }
    }

    mutating func take(_ found: [Double?]) {
        for (place, value) in zip(next(), found) {
            guard let value else {
                end = place
                return
            }
            if (value < 0) != (last.value < 0) {
                // A second change of sign is too narrow to be drawn.
                guard turn == nil else { return end = place }
                turn =
                    last.place < place
                    ? .init(low: last.place, high: place, values: (last.value, value))
                    : .init(low: place, high: last.place, values: (value, last.value))
            }
            last = (place, value)
        }
    }
}
