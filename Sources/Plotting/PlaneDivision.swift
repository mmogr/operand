import EngineInterface

/// The cells of a grid that the curve, or the edge of the domain, is seen to be
/// in, and those it may be in unseen.
struct PlaneDivision {
    /// The most times cells are divided. A branch beside a pole is found a few
    /// cells further along at each.
    static let most = 64
    /// The places a curve is taken to need in each cell it goes through, for
    /// its sides and its join.
    private static let placesForACell = 22
    /// Where the curve is seen to go on in this many of the largest cells or
    /// fewer, it is looked for ahead of where it is seen, so that a call does not
    /// go to each cell a branch goes through.
    private static let few = 24
    private static let reach = 8

    /// Those that can be divided, and whether the curve is seen to be in each.
    private var open: [(cell: PlaneGrid.Cell, isMixed: Bool)] = []
    /// How many it is seen to be in, of every size.
    private var seen = 0

    private init(of grid: PlaneGrid) {
        for cell in grid.cells {
            let isMixed = grid.isMixed(cell)
            if isMixed { seen += 1 }
            if cell.size > 1, isMixed || grid.isNearZero(cell) { open.append((cell, isMixed)) }
        }
    }

    /// Divides them, the largest first, until all are as small as they are to be
    /// or the places might not do for what is found.
    static func divide(_ grid: inout PlaneGrid, by asker: inout PlaneAsker) async throws(EngineError) {
        var division = PlaneDivision(of: grid)
        for _ in 0..<most {
            let (choices, kept) = division.choices(in: grid)
            var divided: PlaneDivision?
            for cells in choices where divided == nil && !cells.isEmpty {
                let missing = grid.missing(for: cells)
                guard missing.count + kept <= asker.left else { continue }
                grid.take(try await asker.ask(missing.map(grid.place)), at: missing)
                var next = grid
                next.divide(cells)
                let found = PlaneDivision(of: next)
                // More can be found than there are places for.
                if found.seen * placesForACell <= asker.left { (divided, grid) = (found, next) }
            }
            guard let divided else { return }
            division = divided
        }
    }

    /// The cells to divide next, and those to divide if there are not the places
    /// for them, which are among the first, so that no round asks twice. With
    /// them, the places to keep for what is known of the curve.
    private func choices(in grid: PlaneGrid) -> (cells: [[PlaneGrid.Cell]], kept: Int) {
        let widest = open.map(\.cell.size).max()
        let wide = open.filter { $0.cell.size == widest }
        let mixed = wide.filter(\.isMixed).map(\.cell)
        // A curve goes through two of the four parts of a cell.
        let kept = (seen + mixed.count) * Self.placesForACell
        guard widest == PlaneGrid.largest, wide.count <= Self.few, !mixed.isEmpty else {
            return ([wide.map(\.cell), mixed], kept)
        }
        let onward = grid.onward(from: mixed, reach: Self.reach)
        return ([onward + onward.flatMap(PlaneGrid.quarters), mixed], kept)
    }
}
