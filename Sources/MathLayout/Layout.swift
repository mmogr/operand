import ExpressionCore

/// A tree laid out: a box for every slot and every node, each knowing what
/// it is for, the pieces a view draws, and a caret for every cursor place. Frames are in ems of the line's
/// font size, x to the right and y down, with the line's top left at the
/// origin.
///
/// The same tree and metrics give the same layout. Layout walks the tree
/// with lists of its own and never calls itself, so a deep tree takes no
/// more stack than a shallow one: it lists the slots and nodes parents
/// first, measures them in the reverse order, so each node's slots are
/// measured before it, and then places them parents first.
public struct Layout: Hashable, Sendable {
    /// One box per slot and node: the line's own slot first, and every box
    /// after its parent's.
    public let boxes: [LayoutBox]
    public let pieces: [Piece]
    /// Every cursor place, with its caret.
    let places: [CaretPlace]
    /// The index in `places` of each place.
    let caretIndex: [Cursor: Int]
    /// The index in `boxes` of the box for each slot and node.
    let boxIndex: [BoxContent: Int]

    /// `tree` laid out, with the sign after `f(x)` drawn `=`, and ≈ before each
    /// node of `rounded`, as part of that node's box.
    public init(_ tree: ExpressionTree, metrics: FontMetrics, rounded: Set<NodeID> = []) {
        let items = Item.list(tree.withItsSignAsDrawn)
        var fragments: [Fragment] = []
        fragments.reserveCapacity(items.count)
        for item in items.reversed() {
            let extents = item.children.map { fragments[items.count - 1 - $0].extent }
            switch item.subject {
            case .slot(_, let slot):
                fragments.append(Row.fragment(slot.nodes.map(\.kind), extents, style: item.style, font: metrics))
            case .node(let node):
                let fragment = NodeLayout(kind: node.kind, style: item.style, font: metrics, extents: extents).fragment
                fragments.append(
                    rounded.contains(node.id) ? fragment.markedRounded(in: item.style, font: metrics) : fragment)
            }
        }
        fragments.reverse()
        // Where each item's baseline starts; an item's is set before it is
        // reached, as its parent comes before it.
        var origins = [Offset](repeating: Offset(across: 0, down: 0), count: items.count)
        origins[0].down = fragments[0].ascent
        var boxes: [LayoutBox] = []
        var pieces: [Piece] = []
        for (index, item) in items.enumerated() {
            let fragment = fragments[index]
            let origin = origins[index]
            for (child, offset) in zip(item.children, fragment.offsets) {
                origins[child] = Offset(across: origin.across + offset.across, down: origin.down + offset.down)
            }
            boxes.append(
                LayoutBox(
                    content: item.content,
                    frame: Rect(
                        left: origin.across, top: origin.down - fragment.ascent, width: fragment.width,
                        height: fragment.ascent + fragment.descent),
                    baseline: origin.down, size: item.style.size(metrics.constants), parent: item.parent))
            pieces += fragment.pieces.map {
                Piece(
                    kind: $0.kind, frame: $0.frame.moved(across: origin.across, down: origin.down),
                    baseline: origin.down + $0.baseline,
                    size: $0.size, box: index)
            }
        }
        self.boxes = boxes
        self.pieces = pieces
        places = Carets.places(items, boxes)
        caretIndex = Dictionary(uniqueKeysWithValues: places.enumerated().map { ($0.element.cursor, $0.offset) })
        boxIndex = Dictionary(uniqueKeysWithValues: boxes.enumerated().map { ($0.element.content, $0.offset) })
    }
}

extension ExpressionTree {
    /// The line with `=` for the `:=` after `f(x)`, as it is written by hand:
    /// `f(x) = x²`, whichever the sign means. After a name alone, as in `a := 5`,
    /// and after a function that no line can define, `:=` is drawn as it is.
    fileprivate var withItsSignAsDrawn: ExpressionTree {
        guard definableFunction != nil, let place = firstRelation, root.nodes[place].kind == .defines else {
            return self
        }
        return settingSign(at: place, defines: false)
    }
}

/// The box of one slot or node.
public struct LayoutBox: Hashable, Sendable {
    public let content: BoxContent
    /// What it covers, the space between a row's nodes left out.
    public let frame: Rect
    /// The y of its baseline.
    public let baseline: Double
    /// The size its glyphs are set at, as a fraction of the line's font
    /// size.
    public let size: Double
    /// The index in `Layout.boxes` of the box it is in: a node's slot, or a
    /// slot's template. `nil` for the line's own slot.
    public let parent: Int?
}

/// What a box is for.
public enum BoxContent: Hashable, Sendable {
    case slot(SlotReference)
    case node(NodeID)
}

/// A slot or a node of the tree, with its style, its parent and its
/// children as indices in the list `list` makes.
struct Item {
    enum Subject {
        case slot(SlotReference, Slot)
        case node(Node)
    }

    let subject: Subject
    let style: Style
    let parent: Int?
    /// Its place among its parent's children: a node's offset in its row,
    /// or a slot's in its template's reading order.
    let offset: Int
    var children: [Int] = []

    var content: BoxContent {
        switch subject {
        case .slot(let reference, _): .slot(reference)
        case .node(let node): .node(node.id)
        }
    }

    /// Every slot and node of `tree`, parents first, breadth first: each
    /// item's children are listed together, in reading order, and their
    /// indices rise in the order they are listed.
    static func list(_ tree: ExpressionTree) -> [Item] {
        var items = [Item(subject: .slot(.root, tree.root), style: .display, parent: nil, offset: 0)]
        var next = 0
        while next < items.count {
            let item = items[next]
            switch item.subject {
            case .slot(_, let slot):
                for (offset, node) in slot.nodes.enumerated() {
                    items[next].children.append(items.count)
                    items.append(Item(subject: .node(node), style: item.style, parent: next, offset: offset))
                }
            case .node(let node):
                for (offset, (role, slot)) in node.kind.slots.enumerated() {
                    items[next].children.append(items.count)
                    items.append(
                        Item(
                            subject: .slot(.slot(role, template: node.id), slot),
                            style: item.style.slot(role, of: node.kind), parent: next, offset: offset))
                }
            }
            next += 1
        }
        return items
    }
}
