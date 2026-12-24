/// A structure and its depth, carried while a row is read so a structure is
/// never built past `Structure.maximumDepth`: a long row of `÷` or `!`
/// nests a level for each.
struct Built {
    let structure: Structure
    let depth: Int

    init(_ structure: Structure, depth: Int = 1) {
        self.structure = structure
        self.depth = depth
    }

    /// What a minus is where it does not fold into a number.
    static let minusOne = Built(.minusOne)

    /// An operation over `children`, or `tooDeep` at `place`.
    static func operation(_ head: Head, _ children: [Built], at place: Selection) throws(ReadingRefusal) -> Built {
        let depth = 1 + (children.map(\.depth).max() ?? 0)
        guard depth <= Structure.maximumDepth else { throw ReadingRefusal(.tooDeep, place) }
        return Built(.operation(head, children.map(\.structure)), depth: depth)
    }

    /// A function applied to `arguments`, or `tooDeep` at `place`.
    static func function(_ name: Name, _ arguments: [Built], at place: Selection) throws(ReadingRefusal) -> Built {
        let depth = 1 + (arguments.map(\.depth).max() ?? 0)
        guard depth <= Structure.maximumDepth else { throw ReadingRefusal(.tooDeep, place) }
        return Built(.function(name, arguments.map(\.structure)), depth: depth)
    }

    /// A matrix of `rows`, or `tooDeep` at `place`: its rows count as a
    /// level, as `Structure.checkBounds()` counts them.
    static func matrix(_ rows: [[Built]], at place: Selection) throws(ReadingRefusal) -> Built {
        let depth = 2 + (rows.flatMap { $0 }.map(\.depth).max() ?? 0)
        guard depth <= Structure.maximumDepth else { throw ReadingRefusal(.tooDeep, place) }
        return Built(.matrix(rows.map { $0.map(\.structure) }), depth: depth)
    }

    /// A nonzero number with its sign changed, or `nil`: the one case where
    /// a minus folds into what it negates, as `fixtures/trial.json` writes
    /// `-1`.
    var folded: Built? {
        switch structure {
        case .whole(let number) where number.digits != "0": Built(.whole(number.negated))
        case .decimal(let number, let scale) where number.digits != "0": Built(.decimal(number.negated, scale: scale))
        default: nil
        }
    }
}

extension WholeNumber {
    /// The number with the other sign. Zero has no sign, so it stays zero.
    var negated: WholeNumber {
        WholeNumber(digits: digits, isNegative: !isNegative)!
    }
}
