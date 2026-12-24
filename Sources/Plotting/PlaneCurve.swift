import EngineInterface

/// What is drawn of an equation or an inequality in x and y: where an
/// expression, its left side less its right, comes to 0, and where it is below
/// it. It is a drawing and never a result (ADR 0002).
public struct PlaneCurve: Hashable, Sendable {
    /// Where the expression is 0: lines of two points or more, each joined up
    /// and none joined to another. One that closes on itself ends with the
    /// point it starts with.
    public let runs: [[Curve.Point]]
    /// Where the expression is below 0, as outlines to be filled as one path:
    /// closed, each without its first point again at its end, against the
    /// clock about what is inside and with the clock about a hole. They never
    /// overlap, so either rule of filling gives the same.
    ///
    /// An outline runs along the curve by the same points `runs` has, along
    /// the edges of what was sampled, a little outside the window, and along
    /// a break or the end of the domain, where there is no curve to draw. In the
    /// cell where a curve crosses itself the two can be part of a cell apart.
    public let region: [[Curve.Point]]
    /// `false` when there was more to look at than there were places for, or
    /// the places were too far apart to tell what is between them, as with a
    /// wave faster than the cells (`PlaneCheck`): there is then nothing here at
    /// all. A fine pass is so too where it had not the places to look in cells
    /// that hold whole shapes.
    ///
    /// It can be whole and lack a part. A fine pass that had not the places for
    /// all of a curve ends branches beside a pole short, further from the pole
    /// than a cell and inside the window, and leaves gaps in curves packed close
    /// together, as those of sin(xy) = ½ are far from the axes. Either pass can
    /// lack loops smaller than its cells, if fewer than 16 of the places
    /// `PlaneCheck` looks at fall on their side of the curve. A coarse pass gives
    /// what it saw in cells too large for it, so it can lack what a fine one
    /// shows.
    public let isWhole: Bool
}

/// Gives the value of an expression at each place it is asked for, in order,
/// as `PointSampler` gives a curve's heights.
public typealias PlaneSampler = @Sendable ([Curve.Point]) async throws(EngineError) -> [Double?]

extension PlaneCurve {
    /// How closely it is looked at.
    public enum Pass: Sendable {
        /// On 33 to 65 cells each way: for while a gesture moves the window.
        case coarse
        /// With each cell the curve is in divided by four each way.
        case fine

        /// The most places it asks for, with those the check of what it saw may
        /// take, which are kept for it alone.
        public var maximumPoints: Int { sharedPoints + PlaneCheck.maximumPlaces }
        fileprivate var sharedPoints: Int { self == .coarse ? 32_000 : 96_000 }
        /// The most calls it makes of its sampler: one for each 2,000 places, and
        /// one more for each round of them, which may not fill its last call.
        public var maximumCalls: Int {
            let searches = PlaneSide.maximumRounds + PlaneJoin.maximumRounds
            let rounds = 2 + searches + (self == .coarse ? 0 : PlaneDivision.most)
            return maximumPoints / mostAtOnce + rounds
        }
    }

    /// The most places one call of the sampler asks for.
    static let mostAtOnce = HeightsRequest.maximumPoints
    private static let nothing = PlaneCurve(runs: [], region: [], isWhole: false)

    /// The curve and, if it `fills`, the region of the expression `sampler`
    /// gives the values of. The same expression in the same window gives the
    /// same.
    ///
    /// The expression is sampled over a lattice (`PlaneGrid`). Each side of a
    /// cell along which it changes sign is narrowed until it is known for a
    /// root or a break (`PlaneNarrowing`), and two roots are joined if there is
    /// a third between them (`PlaneJoin`). So nothing is drawn across a pole or
    /// a jump, or where the expression has no value.
    ///
    /// All it knows of the expression is its samples. A curve along which it
    /// does not change sign, as (x − y)² = 0, is not seen, nor is one that is
    /// whole between the first places and leaves no trace there. A jump over 0
    /// of less than a three hundredth of the change across a cell's side is
    /// taken for a root, as is one between values nearer 0 than 2⁻⁴⁴ that are
    /// each of a few binary digits. A pole is passed over where the curve's two
    /// sides are nearer to each other there than half a cell, or where another
    /// pole is nearer than a cell; what is drawn over it is not on the curve. A curve
    /// ends up to a cell from a jump, from the end of its domain, and from where
    /// it crosses itself at a point it is too flat about. Beside a pole it ends
    /// further from it where a fine pass has not the places to follow every branch.
    public static func sampled(
        in window: PlotWindow, _ pass: Pass, fills: Bool = false, by sampler: @escaping PlaneSampler
    ) async throws(EngineError) -> PlaneCurve {
        var asker = PlaneAsker(sampler: sampler, left: pass.sharedPoints)
        var grid = PlaneGrid(window: window)
        let corners = grid.corners
        grid.take(try await asker.ask(corners.map(grid.place)), at: corners)
        if pass == .fine { try await PlaneDivision.divide(&grid, by: &asker) }
        var trace = PlaneTrace(grid, fills: fills)
        guard try await asker.settle(&trace.sides) else { return nothing }
        trace.findJoins()
        let left = asker.left
        let check = PlaneCheck(trace, of: grid)
        guard check.holds(try await asker.ask(check.places), isFine: pass == .fine) else { return nothing }
        asker.left = left
        guard try await asker.settle(&trace.joins) else { return nothing }
        trace.join()
        return PlaneCurve(runs: trace.runs, region: fills ? trace.region : [], isWhole: true)
    }
}

/// Asks a sampler for places, no more in all than a pass may.
struct PlaneAsker {
    let sampler: PlaneSampler
    var left: Int

    init(sampler: @escaping PlaneSampler, left: Int) {
        self.sampler = sampler
        self.left = left
    }

    /// The values at `places`, in calls of `PlaneCurve.mostAtOnce`, none made
    /// once the task is cancelled.
    mutating func ask(_ places: [Curve.Point]) async throws(EngineError) -> [Double?] {
        var values: [Double?] = []
        for start in stride(from: 0, to: places.count, by: PlaneCurve.mostAtOnce) {
            guard !Task.isCancelled else { throw .cancelled }
            let some = Array(places[start..<min(start + PlaneCurve.mostAtOnce, places.count)])
            let found = try await sampler(some)
            guard found.count == some.count else { throw .failed(.couldNotDoThis) }
            values += found.map { value in value.flatMap { $0.isFinite ? $0 : nil } }
        }
        left -= places.count
        return values
    }

    /// Runs every search to its end, a round of them all at a time, and gives
    /// `false` if the places ran out first.
    mutating func settle(_ searches: inout [some PlaneSearch]) async throws(EngineError) -> Bool {
        while true {
            var places: [Curve.Point] = []
            var asking: [(index: Int, places: Range<Int>)] = []
            for index in searches.indices {
                let next = searches[index].next()
                guard !next.isEmpty else { continue }
                asking.append((index, places.count..<places.count + next.count))
                places += next
            }
            guard !places.isEmpty else { return true }
            guard places.count <= left else { return false }
            let values = try await ask(places)
            for (index, range) in asking { searches[index].take(Array(values[range])) }
        }
    }
}
