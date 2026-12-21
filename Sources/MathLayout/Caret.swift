import ExpressionCore

/// A point in a layout's space: across from the line's left and down from
/// its top, in ems of the line's font size.
public struct Point: Hashable, Sendable {
    public var across: Double
    public var down: Double

    public init(across: Double, down: Double) {
        self.across = across
        self.down = down
    }
}

/// Where a cursor place is drawn: a vertical line `across` from the line's
/// left, from `top` to `bottom`, the height of the place's slot.
public struct Caret: Hashable, Sendable {
    public let across: Double
    public let top: Double
    public let bottom: Double

    /// The square of the distance from `point` to the line.
    func distanceSquared(to point: Point) -> Double {
        let across = point.across - self.across
        let down = max(top - point.down, 0, point.down - bottom)
        return across * across + down * down
    }

    /// The square of the distance from `point` to the line's middle.
    func middleDistanceSquared(to point: Point) -> Double {
        let across = point.across - self.across
        let down = point.down - (top + bottom) / 2
        return across * across + down * down
    }
}

/// A cursor place and its caret.
struct CaretPlace: Hashable, Sendable {
    let cursor: Cursor
    let caret: Caret
}

/// Where each cursor place is drawn.
///
/// In a slot's row, the place between two nodes is midway between them,
/// and the first and last places are at the row's ends; an empty slot's one
/// place is at the middle of its box. Each place spans its slot's height.
///
/// The model gives two places where layout draws one spot (ADR 0008): the
/// place just outside a template and the place at the start or end of a
/// slot that starts or ends where the template does, such as the place
/// before `x²` and the place before its `x`, or the place after `Σ k` and
/// the place after its `k`. The place in the slot is drawn a step inside
/// the place around its template, so the two are told apart by the side of
/// the step a point is on. Where templates pile up at one edge, as in a
/// derivative of a derivative, each level's step is half the one around it,
/// down to `inset` / 64, and a row's end place never passes the midpoint to
/// its neighbour, so every place of a tree within the bounds has its own x.
enum Carets {
    /// The first step, in ems at a slot's size.
    static let inset = 0.05

    /// A row's places, and how many steps deep its first and last stand in
    /// a pile: 0 where they are not stepped.
    private struct Row {
        var acrosses: [Double] = []
        var startPile = 0
        var endPile = 0
    }

    /// The step at `pile` levels into a pile, at a slot's `size`.
    private static func step(_ pile: Int, size: Double) -> Double {
        inset * size / Double(1 << min(pile, 6))
    }

    /// Every place of the tree `items` list, with its caret, the places of
    /// each slot in order and the slots in the order of `items`.
    static func places(_ items: [Item], _ boxes: [LayoutBox]) -> [CaretPlace] {
        var rows = [Row](repeating: Row(), count: items.count)
        var places: [CaretPlace] = []
        for (index, item) in items.enumerated() {
            guard case .slot(let reference, _) = item.subject else { continue }
            let frame = boxes[index].frame
            let nodes = item.children.map { boxes[$0].frame }
            var row = Row(acrosses: [frame.left + frame.width / 2])
            if let first = nodes.first, let last = nodes.last {
                row.acrosses =
                    [first.left] + zip(nodes, nodes.dropFirst()).map { ($0.right + $1.left) / 2 } + [last.right]
                if let template = item.parent, let around = items[template].parent {
                    step(&row, inside: rows[around], at: items[template].offset, size: boxes[index].size)
                }
            }
            rows[index] = row
            places += row.acrosses.enumerated().map {
                CaretPlace(
                    cursor: Cursor(slot: reference, offset: $0.offset),
                    caret: Caret(across: $0.element, top: frame.top, bottom: frame.bottom))
            }
        }
        return places
    }

    /// Steps `row`'s first and last places inside the places of `around`
    /// before and after its template, which is at `offset` there.
    private static func step(_ row: inout Row, inside around: Row, at offset: Int, size: Double) {
        let last = row.acrosses.count - 1
        let start = row.acrosses[0]
        let end = row.acrosses[last]
        let startPile = offset == 0 ? around.startPile : 0
        let before = around.acrosses[offset] + step(startPile, size: size)
        if before > start {
            row.acrosses[0] = min(before, (start + row.acrosses[1]) / 2)
            row.startPile = startPile + 1
        }
        let endPile = offset + 1 == around.acrosses.count - 1 ? around.endPile : 0
        let after = around.acrosses[offset + 1] - step(endPile, size: size)
        if after < end {
            row.acrosses[last] = max(after, (row.acrosses[last - 1] + end) / 2)
            row.endPile = endPile + 1
        }
    }
}
