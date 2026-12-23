/// The curve and the region as they are put together, cell by cell, from what
/// is found along the cells' sides.
///
/// Every place in them is numbered: the lattice's nodes, then the turns along
/// the sides, then the roots found between two turns.
struct PlaneTrace {
    private let grid: PlaneGrid
    private let fills: Bool
    var sides: [PlaneSide] = []
    var joins: [PlaneJoin] = []
    private var ends: [PlaneSide.Ends] = []
    private var cells: [Cell] = []
    /// Which of them each that is not plain is.
    private var numbers: [PlaneGrid.Cell: Int] = [:]
    /// The turns, and which are each side's.
    private var turns: [(place: Curve.Point, turn: PlaneSide.Turn)] = []
    private var links: [Int: [Int]] = [:]
    private var outline = PlaneOutline()
    /// A cell, and the parts of its sides along which the expression is below
    /// 0: each the turn it comes in by, nodes, and the turn it goes out by. One
    /// that is below 0 all round has one part, of nodes alone.
    private struct Cell {
        let cell: PlaneGrid.Cell
        var parts: [[Int]] = []
        var isAllBelow = false
        /// The ways its turns may be joined, the likeliest first, each by the
        /// numbers of its joins.
        var ways: [[Int?]] = []
        /// How many joins each way has of a root to a break, which is none,
        /// and whether one of those is of a root to a pole.
        var halves: [(count: Int, isAtAPole: Bool)] = []
    }

    /// Two turns of a cell that may be joined.
    private struct Pair {
        let first: Int
        let second: Int
    }

    init(_ grid: PlaneGrid, fills: Bool) {
        self.grid = grid
        self.fills = fills
        var known: Set<PlaneSide.Ends> = []
        for cell in grid.cells {
            guard grid.isMixed(cell) else {
                if fills, let node = grid.sides(of: cell).first, let value = grid.value(node), value < 0 {
                    cells.append(Cell(cell: cell, parts: [grid.sides(of: cell)], isAllBelow: true))
                }
                continue
            }
            numbers[cell] = cells.count
            cells.append(Cell(cell: cell))
            for (ends, _) in Self.around(cell, in: grid) where known.insert(ends).inserted {
                guard
                    let side = PlaneSide(
                        from: grid.place(ends.low), grid.value(ends.low), to: grid.place(ends.high),
                        grid.value(ends.high))
                else { continue }
                sides.append(side)
                self.ends.append(ends)
            }
        }
    }

    /// The sides about a cell in order, and whether each is gone along from
    /// its low end.
    private static func around(
        _ cell: PlaneGrid.Cell, in grid: PlaneGrid
    ) -> [(ends: PlaneSide.Ends, isUp: Bool)] {
        let nodes = grid.sides(of: cell)
        return zip(nodes, nodes.dropFirst() + nodes.prefix(1)).map { node, next in
            (PlaneSide.Ends(low: min(node, next), high: max(node, next)), node < next)
        }
    }

    /// Finds the parts of each cell that are below 0, and which of its roots
    /// may be joined. Each side is to have been searched.
    mutating func findJoins() {
        var turnsOf: [PlaneSide.Ends: Range<Int>] = [:]
        for (ends, side) in zip(ends, sides) {
            let start = turns.count
            turns += side.turns
            turnsOf[ends] = start..<turns.count
        }
        for index in cells.indices where !cells[index].isAllBelow {
            cells[index].parts = parts(of: cells[index].cell, turnsOf)
            let pairs = pairs(of: cells[index])
            cells[index].halves = pairs.map { pairs in
                let halves = pairs.filter { isRoot($0.first) != isRoot($0.second) }
                return (halves.count, halves.contains { isPole($0.first) || isPole($0.second) })
            }
            cells[index].ways = pairs.map { $0.map { joined($0.first, $0.second, in: cells[index].cell) } }
        }
    }

    /// Whether nothing is seen in `cell`: it is all on one side of 0.
    func isPlain(_ cell: PlaneGrid.Cell) -> Bool { numbers[cell] == nil }

    /// Whether the expression is below 0 at `place`, in `cell`, as the cell is
    /// to be drawn: `nil` where it has no value about it, and where that is not
    /// known before the cell's turns are joined. The sides are to have been
    /// searched.
    func isBelow(_ place: Curve.Point, in cell: PlaneGrid.Cell) -> Bool? {
        guard let index = numbers[cell] else {
            return grid.sides(of: cell).first.flatMap(grid.value).map { $0 < 0 }
        }
        let parts = cells[index].parts
        guard parts.count < 2 else { return nil }
        guard let corners = parts.first?.map(self.place) else { return false }
        var isInside = false
        for (here, next) in zip(corners, corners.dropFirst() + corners.prefix(1))
        where (here.height > place.height) != (next.height > place.height) {
            let part = (place.height - here.height) / (next.height - here.height)
            if place.across < here.across + (next.across - here.across) * part { isInside.toggle() }
        }
        return isInside
    }

    private func isPole(_ number: Int) -> Bool { turns[number - grid.count].turn == .pole }
    private func isRoot(_ number: Int) -> Bool { turns[number - grid.count].turn == .root }

    private func parts(of cell: PlaneGrid.Cell, _ turnsOf: [PlaneSide.Ends: Range<Int>]) -> [[Int]] {
        var parts: [[Int]] = []
        var part: [Int] = []
        var isBelow = false
        for (ends, isUp) in Self.around(cell, in: grid) {
            let node = isUp ? ends.low : ends.high
            isBelow = grid.value(node).map { $0 < 0 } ?? false
            if isBelow { part.append(node) }
            let found = turnsOf[ends].map(Array.init) ?? []
            for turn in isUp ? found : found.reversed() {
                part.append(grid.count + turn)
                if isBelow {
                    parts.append(part)
                    part = []
                }
                isBelow.toggle()
            }
        }
        // What the round began in the middle of is the end of its last part.
        if !part.isEmpty, !parts.isEmpty { parts[0] = part + parts[0] }
        return parts
    }

    /// The ways to join the turns of a cell: each part's own two; and, of two
    /// parts, one's to the other's, or across each other.
    ///
    /// Two roots are joined where the turns of a break are beside each other
    /// about the cell, so that the break leaves them on one side of it, and
    /// not where it comes between them.
    private func pairs(of cell: Cell) -> [[Pair]] {
        let turns = cell.parts.map { (first: $0[0], last: $0[$0.count - 1]) }
        var pairs = [turns.map { Pair(first: $0.last, second: $0.first) }]
        guard turns.count == 2 else { return pairs }
        pairs.append([
            Pair(first: turns[0].last, second: turns[1].first), Pair(first: turns[1].last, second: turns[0].first),
        ])
        // Two curves cross only where there is no break.
        if turns.allSatisfy({ isRoot($0.first) && isRoot($0.last) }) {
            pairs.append([
                Pair(first: turns[0].first, second: turns[1].first),
                Pair(first: turns[0].last, second: turns[1].last),
            ])
        }
        return pairs
    }

    /// The number of a new join of two turns, or `nil` if either is no root.
    private mutating func joined(_ first: Int, _ second: Int, in cell: PlaneGrid.Cell) -> Int? {
        guard isRoot(first), isRoot(second) else { return nil }
        let low = grid.place(grid.node(cell.column, cell.row))
        let high = grid.place(grid.node(cell.column + cell.size, cell.row + cell.size))
        joins.append(
            PlaneJoin(
                first, at: place(first), second, at: place(second),
                cell: (high.across - low.across, high.height - low.height)))
        return joins.count - 1
    }

    /// Puts the runs and the outlines together. Each join is to have been
    /// searched.
    mutating func join() {
        for cell in cells {
            guard !cell.isAllBelow else {
                outline.add(cell.parts[0])
                continue
            }
            let way = cell.ways.indices.min { first, second in
                (cell.halves[first].count + missing(cell.ways[first]), bend(cell.ways[first]))
                    < (cell.halves[second].count + missing(cell.ways[second]), bend(cell.ways[second]))
            }
            guard let way else { continue }
            var middles: [Int?] = []
            for index in cell.ways[way] {
                guard let index, joins[index].root != nil else {
                    middles.append(nil)
                    continue
                }
                let middle = grid.count + turns.count + index
                middles.append(middle)
                for turn in [joins[index].first, joins[index].second] {
                    links[turn, default: []].append(middle)
                    links[middle, default: []].append(turn)
                }
            }
            if fills { fill(cell.parts, way: way, middles) }
        }
    }

    private func missing(_ way: [Int?]) -> Int { way.count { $0.map { joins[$0].root == nil } ?? false } }
    private func bend(_ way: [Int?]) -> Double {
        way.compactMap { $0.map { joins[$0].bend } }.reduce(0) { $0 + ($1.isFinite ? $1 : 0) }
    }

    /// Adds what is below 0 in a cell, its turns joined in one of its ways.
    private mutating func fill(_ parts: [[Int]], way: Int, _ middles: [Int?]) {
        switch way {
        case 0: for (part, middle) in zip(parts, middles) { outline.add(part + [middle].compactMap(\.self)) }
        case 1: outline.add(parts[0] + [middles[0]].compactMap(\.self) + parts[1] + [middles[1]].compactMap(\.self))
        default: for part in parts { outline.add(part + [middles[0]].compactMap(\.self)) }
        }
    }

    private func place(_ number: Int) -> Curve.Point {
        if number < grid.count { return grid.place(number) }
        let turn = number - grid.count
        return turn < turns.count ? turns[turn].place : joins[turn - turns.count].root!
    }

    /// The outlines of what is below 0, without the nodes that lie on a line
    /// of the lattice between the two places beside them.
    var region: [[Curve.Point]] {
        outline.loops.map { loop in
            let places = loop.map(place)
            return loop.indices.filter { index in
                guard loop[index] < grid.count else { return true }
                let (before, here, after) = (
                    places[(index + loop.count - 1) % loop.count], places[index], places[(index + 1) % loop.count]
                )
                return
                    !(before.across == here.across && here.across == after.across
                    || before.height == here.height && here.height == after.height)
            }.map { places[$0] }
        }
    }

    /// The joined roots, end to end: first the lines that have ends, then
    /// those that close.
    var runs: [[Curve.Point]] {
        var links = links
        var runs: [[Curve.Point]] = []
        for start in links.keys.filter({ links[$0]?.count == 1 }).sorted() + links.keys.sorted()
        where links[start]?.isEmpty == false {
            var run = [start]
            while let last = run.last, let next = links[last]?.first {
                links[last]?.removeFirst()
                if let back = links[next]?.firstIndex(of: last) { links[next]?.remove(at: back) }
                run.append(next)
            }
            runs.append(run.map(place))
        }
        return runs
    }
}

/// The edges of many shapes put together: where two lie side by side the edge
/// between them goes, and what is left is the outline of the whole.
struct PlaneOutline {
    private struct Edge: Hashable {
        let start: Int
        let end: Int
    }

    private var edges: Set<Edge> = []

    /// Adds a shape by its corners, against the clock.
    mutating func add(_ shape: [Int]) {
        for (start, end) in zip(shape, shape.dropFirst() + shape.prefix(1)) where start != end {
            if edges.remove(Edge(start: end, end: start)) == nil { edges.insert(Edge(start: start, end: end)) }
        }
    }

    var loops: [[Int]] {
        var next: [Int: [Int]] = [:]
        for edge in edges { next[edge.start, default: []].append(edge.end) }
        for start in next.keys { next[start]?.sort() }
        var loops: [[Int]] = []
        for start in next.keys.sorted() {
            while var place = next[start]?.popLast() {
                var loop = [start]
                while place != start, let onward = next[place]?.popLast() {
                    loop.append(place)
                    place = onward
                }
                loops.append(loop)
            }
        }
        return loops
    }
}
