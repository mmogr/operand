/// Whether the cells of a grid are small enough for what is in them: one more
/// place in each of the largest is looked at, and has to be on the side of 0
/// that it is on as the cells are to be drawn.
///
/// A wave faster than the cells has a slower one's values at their corners, and
/// would be drawn as that. The places are in no pattern, so however many turns
/// the wave makes between two lines of the lattice, it is as often on the wrong
/// side at them as it would be anywhere.
struct PlaneCheck {
    /// The most places it takes: one in each cell of the largest grid.
    static let maximumPlaces = 65 * 65
    /// The places are judged by squares of this many cells a side, as a wave may
    /// be too fast in one part of the window alone.
    private static let side = 8
    /// The most places of a square that may be on the wrong side. Beside a pole
    /// a curve is thinner than any cell, and a third of them can be.
    private static let mostWrong = 24
    /// Where this many places or more, and half or more of all those that were
    /// to be on one side, are on the other, the cells saw a wave and not a shape.
    private static let fewestWrong = 16
    /// Where that many places or more are on one side of 0, and the drawing has
    /// no more than one in this many of them there, it does not show that side. A
    /// wave that is on the other side almost everywhere is caught by this alone.
    /// Beside poles a drawing that is right can have but one in 16.
    private static let mostUnseen = 20
    /// A fine pass has looked in every cell the curve may be in, or had not the
    /// places to. Where more than one in this many of the places in cells with
    /// nothing in them is on the wrong side, it had not, and whole shapes are
    /// missing. Beside poles it comes to one in 19 in a drawing that is right.
    private static let mostHidden = 18

    private struct Expected {
        let square: [Int]
        let isBelow: Bool
        let isPlain: Bool
    }

    let places: [Curve.Point]
    private let expected: [Expected]

    /// `trace` is to have had its sides searched.
    init(_ trace: PlaneTrace, of grid: PlaneGrid) {
        let looked = grid.largestCells.compactMap { cell -> (place: Curve.Point, expected: Expected)? in
            let (place, about) = grid.sample(in: cell)
            guard let isBelow = trace.isBelow(place, in: about) else { return nil }
            let square = [cell.column, cell.row].map { $0 / PlaneGrid.largest / Self.side }
            return (place, Expected(square: square, isBelow: isBelow, isPlain: trace.isPlain(about)))
        }
        places = looked.map(\.place)
        expected = looked.map(\.expected)
    }

    /// Whether they are, by the values at `places`. One with none says nothing.
    func holds(_ values: [Double?], isFine: Bool) -> Bool {
        var wrong: [[Int]: Int] = [:]
        var (below, above, plain) = (Count(), Count(), Count())
        var (areBelow, areAbove) = (Count(), Count())
        for (expected, value) in zip(expected, values) {
            guard let value else { continue }
            let isWrong = (value < 0) != expected.isBelow
            if expected.isBelow { below.add(isWrong) } else { above.add(isWrong) }
            if value < 0 { areBelow.add(isWrong) } else { areAbove.add(isWrong) }
            if expected.isPlain { plain.add(isWrong) }
            if isWrong { wrong[expected.square, default: 0] += 1 }
        }
        return wrong.values.allSatisfy { $0 <= Self.mostWrong } && !below.isAWave && !above.isAWave
            && !areBelow.isUnseen && !areAbove.isUnseen
            && (!isFine || plain.wrong * Self.mostHidden <= plain.all)
    }

    /// Places that were to be on one side of 0, or are, and how many of them
    /// the drawing has on the other.
    private struct Count {
        var all = 0
        var wrong = 0

        mutating func add(_ isWrong: Bool) {
            all += 1
            if isWrong { wrong += 1 }
        }

        var isAWave: Bool { wrong >= fewestWrong && wrong * 2 >= all }
        var isUnseen: Bool { wrong >= fewestWrong && (all - wrong) * mostUnseen <= all }
    }
}

extension PlaneGrid {
    /// A place in one of the largest cells, which stays where it is as the
    /// window pans, and the cell about it that is not divided.
    fileprivate func sample(in cell: Cell) -> (place: Curve.Point, about: Cell) {
        let (low, high) = (corner(cell), corner(cell, isHigh: true))
        let (width, height) = (high.across - low.across, high.height - low.height)
        let numbers = [low.across / width, low.height / height].map { ($0 - Self.shift).rounded() }
        let right = Self.part(numbers[0], numbers[1])
        let above = Self.part(numbers[1], right)
        let place = Curve.Point(across: low.across + width * right, height: low.height + height * above)
        var (part, about) = ((right: right, above: above), cell)
        while isDivided(about) {
            let (isRight, isAbove) = (part.right >= 0.5, part.above >= 0.5)
            about = Self.quarters(of: about)[(isRight ? 1 : 0) + (isAbove ? 2 : 0)]
            part = (part.right * 2 - (isRight ? 1 : 0), part.above * 2 - (isAbove ? 1 : 0))
        }
        return (place, about)
    }

    private func corner(_ cell: Cell, isHigh: Bool = false) -> Curve.Point {
        let size = isHigh ? cell.size : 0
        return place(node(cell.column + size, cell.row + size))
    }

    /// A number from 0 to 1 made of two others, and as good as at random.
    private static func part(_ one: Double, _ other: Double) -> Double {
        var bits = one.bitPattern &* 0x9E37_79B9_7F4A_7C15 ^ other.bitPattern
        for multiplier in [0xBF58_476D_1CE4_E5B9, 0x94D0_49BB_1331_11EB] as [UInt64] {
            bits = (bits ^ bits >> 30) &* multiplier
        }
        return Double(bits >> 32) / 0x1p32
    }
}
