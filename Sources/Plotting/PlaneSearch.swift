/// A line looked along, a round at a time, for what an expression does there.
protocol PlaneSearch {
    /// The places it is to be sampled at next: none once the search has ended.
    mutating func next() -> [Curve.Point]
    mutating func take(_ found: [Double?])
}

/// The part of a cell's side between two nodes that are not alike, searched
/// for what is between them.
struct PlaneSide: PlaneSearch {
    /// What makes a place below 0 end along a side.
    enum Turn {
        /// The expression passes through 0.
        case root
        /// It grows without end to both sides of here, one above 0 and one
        /// below.
        case pole
        /// It changes sign where it is not known to be 0, or has no value from
        /// there on.
        case edge
    }

    /// The node to the left or below, and the other.
    struct Ends: Hashable {
        let low: Int
        let high: Int
    }

    static let maximumRounds = PlaneDomainEnd.rounds + PlaneNarrowing.maximumRounds

    private let start: Curve.Point
    private let end: Curve.Point
    private let narrowest: Double
    private var narrowing: PlaneNarrowing?
    private var domain: PlaneDomainEnd?
    private var isFromLow = true
    private var domainRounds = 0

    /// `nil` when the values at both ends are alike.
    init?(from start: Curve.Point, _ low: Double?, to end: Curve.Point, _ high: Double?) {
        (self.start, self.end) = (start, end)
        narrowest = Self.narrowest(from: start, to: end)
        switch (low, high) {
        case (let low?, let high?):
            guard (low < 0) != (high < 0) else { return nil }
            narrowing = PlaneNarrowing(.init(low: 0, high: 1, values: (low, high)), narrowest: narrowest)
        case (let value?, nil), (nil, let value?):
            isFromLow = low != nil
            domain = PlaneDomainEnd(value: value, isFromLow: isFromLow)
        case (nil, nil): return nil
        }
    }

    /// 16 of the doubles there are along a line, as a part of it.
    static func narrowest(from start: Curve.Point, to end: Curve.Point) -> Double {
        let across = max(abs(start.across), abs(end.across)).ulp / abs(end.across - start.across)
        let upward = max(abs(start.height), abs(end.height)).ulp / abs(end.height - start.height)
        return 16 * min(across.isFinite ? across : .infinity, upward.isFinite ? upward : .infinity)
    }

    static func place(_ part: Double, from start: Curve.Point, to end: Curve.Point) -> Curve.Point {
        Curve.Point(
            across: start.across + (end.across - start.across) * part,
            height: start.height + (end.height - start.height) * part)
    }

    mutating func next() -> [Curve.Point] {
        if let domain, domainRounds < PlaneDomainEnd.rounds {
            return domain.next().map { Self.place($0, from: start, to: end) }
        }
        return narrowing?.next().map { Self.place($0, from: start, to: end) } ?? []
    }

    mutating func take(_ found: [Double?]) {
        guard domain != nil, domainRounds < PlaneDomainEnd.rounds else {
            narrowing?.take(found)
            return
        }
        domain?.take(found)
        domainRounds += 1
        if domainRounds == PlaneDomainEnd.rounds, let turn = domain?.turn {
            narrowing = PlaneNarrowing(turn, narrowest: narrowest)
        }
    }

    /// The turns along the side, from its low end.
    var turns: [(place: Curve.Point, turn: Turn)] {
        var turns: [(part: Double, turn: Turn)] = []
        if let narrowing {
            let turn: Turn =
                switch narrowing.verdict {
                case .root: .root
                case .pole: .pole
                case .gap, nil: .edge
                }
            turns.append((narrowing.place, turn))
        }
        if let last = domain?.last, last.value < 0 { turns.append((last.place, .edge)) }
        if !isFromLow { turns.reverse() }
        return turns.map { (Self.place($0.part, from: start, to: end), $0.turn) }
    }
}

/// Two roots on a cell's sides, joined only if there is a third between them
/// and the expression stays near 0 along the lines from it to each.
///
/// It is looked for across the middle of the line that joins the two, no
/// further from it than one and a half times its length. So two branches of a
/// curve with a pole between them are not joined, and a curve that bends in
/// the cell gets the point it bends through. The third may be on one of two
/// branches that both go up beside a pole, as those of 1/x² do. A line that
/// goes over the pole then has values far larger than those the third was
/// found between.
struct PlaneJoin: PlaneSearch {
    /// How far across the middle each attempt looks, as a part of the line's
    /// length, and how much of the line's own direction it leans by. Where two
    /// curves cross at right angles, straight across one is along the other.
    private static let attempts = [(reach: 0.6, lean: 0.0), (0.15, 0), (1.5, 0), (0.6, 0.6)]

    static let maximumRounds = attempts.count + PlaneNarrowing.maximumRounds + PlaneCrest.maximumRounds

    /// The numbers of the two turns.
    let first: Int
    let second: Int
    private let start: Curve.Point
    private let end: Curve.Point
    /// The width and the height of the cell.
    private let cell: (width: Double, height: Double)
    private var attempt = 0
    private var ends: (low: Curve.Point, high: Curve.Point)?
    private var narrowing: PlaneNarrowing?
    /// The lines from the two to the third.
    private var crests: [PlaneCrest] = []

    init(
        _ first: Int, at start: Curve.Point, _ second: Int, at end: Curve.Point, cell: (width: Double, height: Double)
    ) {
        (self.first, self.second) = (first, second)
        (self.start, self.end) = (start, end)
        self.cell = cell
    }

    private var middle: Curve.Point { PlaneSide.place(0.5, from: start, to: end) }

    mutating func next() -> [Curve.Point] {
        if let third {
            return zip([start, end], crests).flatMap { place, crest in
                crest.next().map { PlaneSide.place($0, from: place, to: third) }
            }
        }
        if let narrowing, let ends {
            var search = narrowing
            let asked = search.next().map { PlaneSide.place($0, from: ends.low, to: ends.high) }
            self.narrowing = search
            return asked
        }
        guard attempt < Self.attempts.count, !isShort else { return [] }
        // The line as it is seen in the cell, and turned a quarter.
        let (reach, lean) = Self.attempts[attempt]
        let along = (
            across: (end.across - start.across) / cell.width, upward: (end.height - start.height) / cell.height
        )
        let across = (-along.upward + along.across * lean) * reach * cell.width
        let upward = (along.across + along.upward * lean) * reach * cell.height
        ends = (
            Curve.Point(across: middle.across - across, height: middle.height - upward),
            Curve.Point(across: middle.across + across, height: middle.height + upward)
        )
        return [ends!.low, ends!.high]
    }

    mutating func take(_ found: [Double?]) {
        guard third == nil else {
            var rest = found[...]
            for index in crests.indices {
                let count = crests[index].next().count
                crests[index].take(Array(rest.prefix(count)))
                rest = rest.dropFirst(count)
            }
            return
        }
        guard narrowing == nil else {
            narrowing?.take(found)
            return
        }
        guard let ends, let low = found[0], let high = found[1], (low < 0) != (high < 0) else { return attempt += 1 }
        crests = Array(repeating: PlaneCrest(reach: max(abs(low), abs(high))), count: 2)
        // The roots at its ends are known for roots, so what is between them
        // needs less to be one.
        narrowing = PlaneNarrowing(
            .init(low: 0, high: 1, values: (low, high)),
            narrowest: PlaneSide.narrowest(from: ends.low, to: ends.high), proof: 1)
    }

    /// Two roots too close to look between, as where a curve passes a corner.
    private var isShort: Bool {
        abs(end.across - start.across) < cell.width / 1024 && abs(end.height - start.height) < cell.height / 1024
    }

    /// The root found between the two, or `nil` where they are not joined.
    var root: Curve.Point? { isShort ? middle : crests.allSatisfy { $0.isNear == true } ? third : nil }

    private var third: Curve.Point? {
        guard let narrowing, let ends, narrowing.verdict == .root else { return nil }
        return PlaneSide.place(narrowing.place, from: ends.low, to: ends.high)
    }

    /// How far the curve bends from the line that joins the two, in cells.
    var bend: Double {
        guard let root else { return .infinity }
        return abs(root.across - middle.across) / cell.width + abs(root.height - middle.height) / cell.height
    }
}

/// A line that joins two roots, looked along for a pole it goes over: where
/// the expression is furthest from 0 there, and how far that is.
struct PlaneCrest {
    static let maximumRounds = 6

    /// How far from 0 the values are that a root beside the line was found
    /// between. A line that is a curve's own chord is far nearer than that.
    let reach: Double
    /// Whether it stays near 0, once that is known.
    private(set) var isNear: Bool?
    private var middle = 0.5
    private var width = 0.5
    private var rounds = 0

    init(reach: Double) {
        self.reach = reach
    }

    func next() -> [Double] {
        isNear == nil ? [middle - width / 2, middle, middle + width / 2] : []
    }

    mutating func take(_ found: [Double?]) {
        rounds += 1
        guard let furthest = zip(next(), found).max(by: { Self.size($0.1) < Self.size($1.1) }) else { return }
        let size = Self.size(furthest.1)
        if size > reach * 2 {
            isNear = false
        } else if size < reach / 8 || rounds == Self.maximumRounds {
            isNear = true
        }
        middle = furthest.0
        width /= 2
    }

    private static func size(_ value: Double?) -> Double { value.map(abs) ?? .infinity }
}
