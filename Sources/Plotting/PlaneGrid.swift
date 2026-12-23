/// The places in and about a window at which an expression in x and y is
/// sampled first: a lattice, and square cells of it, each four, two or one
/// of its steps across.
///
/// The lines are at multiples of a power of two moved by the same part of a
/// step, so they stay where they are as the window pans, and none is at 0 or
/// another round number, where a pole or the edge of a domain is likely. A
/// large cell has values at its corners, and at any place on its sides where a
/// smaller one beside it has a corner, so two cells always agree about the
/// side they share.
struct PlaneGrid {
    /// How many steps across the largest cells are.
    static let largest = 4
    static let shift = 0.381_966_011_250_105

    struct Cell: Hashable {
        let column: Int
        let row: Int
        let size: Int
    }

    /// The lattice's lines.
    let across: [Double]
    let upward: [Double]
    private let columns: Int
    private let rows: Int
    private var isAsked: [Bool]
    /// The values at the nodes, one that is not a number where there is none.
    private var values: [Double]
    /// Which cells of each size, by how many times it halves to one step, are
    /// divided.
    private var isDivided: [[Bool]]

    init(window: PlotWindow) {
        across = Self.lines(window.across)
        upward = Self.lines(window.upward)
        columns = (across.count - 1) / Self.largest
        rows = (upward.count - 1) / Self.largest
        isAsked = Array(repeating: false, count: across.count * upward.count)
        values = Array(repeating: .nan, count: across.count * upward.count)
        isDivided = [1, 2, 4].map { [columns, rows] size in
            Array(
                repeating: false, count: size == 1 ? 0 : columns * rows * (Self.largest / size) * (Self.largest / size))
        }
    }

    /// 33 to 65 of the largest cells across a span, the last of which holds its
    /// end.
    private static func lines(_ span: ClosedRange<Double>) -> [Double] {
        let step = Double(
            sign: .plus, exponent: ((span.upperBound - span.lowerBound) / 32).exponent, significand: 1)
        let first = (span.lowerBound / step - shift).rounded(.down)
        var lines = [(first + shift) * step]
        var cell = first
        while lines[lines.count - 1] < span.upperBound {
            for part in 1...largest { lines.append((cell + shift + Double(part) / Double(largest)) * step) }
            cell += 1
        }
        return lines
    }

    var count: Int { values.count }

    func node(_ column: Int, _ row: Int) -> Int { row * across.count + column }

    func place(_ node: Int) -> Curve.Point {
        Curve.Point(across: across[node % across.count], height: upward[node / across.count])
    }

    func value(_ node: Int) -> Double? { values[node].isNaN ? nil : values[node] }

    /// The corners of the largest cells.
    var corners: [Int] {
        stride(from: 0, to: upward.count, by: Self.largest).flatMap { row in
            stride(from: 0, to: across.count, by: Self.largest).map { node($0, row) }
        }
    }

    mutating func take(_ found: [Double?], at nodes: [Int]) {
        for (node, value) in zip(nodes, found) {
            isAsked[node] = true
            values[node] = value ?? .nan
        }
    }

    /// Every cell that is not divided, along each row from the lowest.
    var cells: [Cell] {
        var cells: [Cell] = []
        func add(_ cell: Cell) {
            guard isDivided(cell) else {
                cells.append(cell)
                return
            }
            for quarter in Self.quarters(of: cell) { add(quarter) }
        }
        for cell in largestCells { add(cell) }
        return cells
    }

    /// The largest cells, divided or not.
    var largestCells: [Cell] {
        (0..<rows).flatMap { row in
            (0..<columns).map { Cell(column: $0 * Self.largest, row: row * Self.largest, size: Self.largest) }
        }
    }

    func isDivided(_ cell: Cell) -> Bool { cell.size > 1 && isDivided[cell.size.trailingZeroBitCount][index(cell)] }

    static func quarters(of cell: Cell) -> [Cell] {
        let half = cell.size / 2
        return [(0, 0), (half, 0), (0, half), (half, half)].map { column, row in
            Cell(column: cell.column + column, row: cell.row + row, size: half)
        }
    }

    private func index(_ cell: Cell) -> Int {
        cell.row / cell.size * columns * (Self.largest / cell.size) + cell.column / cell.size
    }

    /// The nodes about a cell that have been asked for, against the clock
    /// from its lowest corner.
    func sides(of cell: Cell) -> [Int] {
        let (left, low, size) = (cell.column, cell.row, cell.size)
        let round =
            (0..<size).map { node(left + $0, low) } + (0..<size).map { node(left + size, low + $0) }
            + (0..<size).map { node(left + size - $0, low + size) } + (0..<size).map { node(left, low + size - $0) }
        return round.filter { isAsked[$0] }
    }

    /// Whether the places about a cell are not all alike: below 0, not below
    /// 0, or without a value.
    func isMixed(_ cell: Cell) -> Bool { edges(of: cell).contains { isMixed($0, size: cell.size) } }

    /// A side of a cell.
    private struct Edge {
        let first: Int
        /// How far each node is from the one before.
        let step: Int
        /// The way over the cell from it, in columns and rows.
        let over: [Int]
    }

    private func edges(of cell: Cell) -> [Edge] {
        let (low, high) = (node(cell.column, cell.row), node(cell.column, cell.row + cell.size))
        let row = across.count
        return [
            Edge(first: low, step: 1, over: [0, 1]), Edge(first: high, step: 1, over: [0, -1]),
            Edge(first: low, step: row, over: [1, 0]), Edge(first: low + cell.size, step: row, over: [-1, 0]),
        ]
    }

    private func isMixed(_ edge: Edge, size: Int) -> Bool {
        let kind = kind(edge.first)
        return (1...size).contains { step in
            let node = edge.first + step * edge.step
            return isAsked[node] && self.kind(node) != kind
        }
    }

    /// 0 for a node without a value, and otherwise which side of 0 it is on.
    private func kind(_ node: Int) -> Int { values[node].isNaN ? 0 : values[node] < 0 ? 1 : 2 }

    /// `cells`, all of the largest size, and up to `reach` more of them in a line
    /// from each side a curve is seen to come in by, short of one that is
    /// divided.
    func onward(from cells: [Cell], reach: Int) -> [Cell] {
        var found = cells
        var known = Set(cells)
        for cell in cells {
            for edge in edges(of: cell) where isMixed(edge, size: cell.size) {
                for step in 1...reach {
                    let next = Cell(
                        column: cell.column + edge.over[0] * step * cell.size,
                        row: cell.row + edge.over[1] * step * cell.size, size: cell.size)
                    guard (0..<across.count - 1).contains(next.column), (0..<upward.count - 1).contains(next.row),
                        !isDivided(next)
                    else { break }
                    if known.insert(next).inserted { found.append(next) }
                }
            }
        }
        return found
    }

    /// Whether the expression might come to 0 inside a cell though it does not
    /// change sign about it: a corner is no further from 0 than it is from one
    /// that far beside it.
    func isNearZero(_ cell: Cell) -> Bool {
        let size = cell.size
        for (column, row) in [(0, 0), (size, 0), (0, size), (size, size)] {
            let (column, row) = (cell.column + column, cell.row + row)
            guard let value = self.value(node(column, row)) else { continue }
            for (right, above) in [(size, 0), (-size, 0), (0, size), (0, -size)] {
                guard across.indices.contains(column + right), upward.indices.contains(row + above),
                    let other = self.value(node(column + right, row + above))
                else { continue }
                if abs(value) <= abs(other / 2 - value / 2) * 2 { return true }
            }
        }
        return false
    }

    /// The nodes to ask for before `cells` can each be divided into four.
    func missing(for cells: [Cell]) -> [Int] {
        var nodes: Set<Int> = []
        for cell in cells {
            let half = cell.size / 2
            for row in 0...2 {
                for column in 0...2 { nodes.insert(node(cell.column + column * half, cell.row + row * half)) }
            }
        }
        return nodes.filter { !isAsked[$0] }.sorted()
    }

    mutating func divide(_ cells: [Cell]) {
        for cell in cells { isDivided[cell.size.trailingZeroBitCount][index(cell)] = true }
    }
}
