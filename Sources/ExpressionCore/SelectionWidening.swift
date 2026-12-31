/// Widening a selection one level at a time, and the path of levels from a
/// selection to the line's own row.
///
/// Inside one row, the levels are the runs the reading gives a meaning
/// (`ReadingRule`): a number, a number with its degree mark, an operand
/// with its factorial marks, a call of a function defined above, a term
/// of a sum, a side of a relation, and an item between
/// commas, then the whole slot. Each is a run of the row, so a selection
/// holds it, and widening passes through each, so a tap reaches `3y` in
/// `2x − 3y = 8` before the left side. A term does not take the `+` or `−`
/// before it: that operator joins two terms and belongs to neither, and a
/// term selected without it can be wrapped or deleted and leave the
/// operator joining what is left. Past the whole slot, the next level is
/// the template that holds it, a run of one in the row around it, and so
/// on up to the line's own row, where widening stays. A level the same run
/// as the one before it is not a level of its own.
extension ExpressionTree {
    /// The selection one level wider, or the same selection at the line's
    /// own row or when the tree has no such run, with `names` for what the
    /// definitions above the line give each name.
    public func widening(_ selection: Selection, with names: [Name: NameMeaning] = [:]) -> Selection {
        unread(selection, calls: readParts(with: names)?.calls ?? []).dropFirst().first?.selection ?? selection
    }

    /// The levels from `selection` itself to the line's own row, each wider
    /// than the one before; empty when the tree has no such run.
    public func path(from selection: Selection, with names: [Name: NameMeaning] = [:]) -> [SelectionLevel] {
        let parts = readParts(with: names)
        let levels = unread(selection, calls: parts?.calls ?? [])
        guard let meanings = parts?.meanings else { return levels }
        return levels.map { SelectionLevel(selection: $0.selection, name: $0.name, meaning: meanings[$0.selection]) }
    }

    /// The levels from `selection`, with no meaning given to any, and with
    /// each of `calls` around it a level.
    private func unread(_ selection: Selection, calls: [Selection]) -> [SelectionLevel] {
        guard contains(selection), let nodes = slot(selection.slot)?.nodes else { return [] }
        let run = selection.range
        let name = run.count == 1 ? nodes[run.lowerBound].kind.levelName : "selection"
        return levels(from: SelectionLevel(selection: selection, name: name), calls: calls)
    }

    /// The levels from the node around `cursor`, the one before it or else
    /// the one after it, to the line's own row; from the slot itself when
    /// the slot is empty; empty when the cursor names no place.
    public func path(from cursor: Cursor, with names: [Name: NameMeaning] = [:]) -> [SelectionLevel] {
        guard contains(cursor), let nodes = slot(cursor.slot)?.nodes else { return [] }
        let offset = cursor.offset > 0 ? cursor.offset - 1 : cursor.offset
        let run = nodes.isEmpty ? 0..<0 : offset..<offset + 1
        return path(from: Selection(slot: cursor.slot, range: run), with: names)
    }

    private func levels(from start: SelectionLevel, calls: [Selection]) -> [SelectionLevel] {
        var path = [start]
        var current = start.selection
        while true {
            guard let nodes = slot(current.slot)?.nodes else { return path }
            let role: SlotRole? =
                if case .slot(let role, _) = current.slot { role } else { nil }
            let called = calls.filter { $0.slot == current.slot }.map(\.range)
            var widths = RowLevels(nodes: nodes, role: role, calls: called).levels(around: current.range)
            widths.append((0..<nodes.count, role?.levelName ?? "line"))
            for (range, name) in widths {
                if range.count > current.range.count {
                    current = Selection(slot: current.slot, range: range)
                    path.append(SelectionLevel(selection: current, name: name))
                } else if let last = path.last, ["selection", "digit"].contains(last.name) {
                    // A run the selection already is: it takes the level's name.
                    path[path.count - 1] = SelectionLevel(selection: current, name: name)
                }
            }
            guard case .slot(_, let id) = current.slot, let place = location(of: id), let template = node(at: place)
            else { return path }
            current = Selection(slot: place.slot, range: place.offset..<place.offset + 1)
            path.append(SelectionLevel(selection: current, name: template.kind.levelName))
        }
    }
}

/// The runs of one row the reading gives a meaning, around a run of it.
struct RowLevels {
    let nodes: [Node]
    let role: SlotRole?
    /// The runs of the row read as calls of functions defined above.
    var calls: [Range<Int>] = []

    /// What a node splits the row at: `+` or `−` between terms, `=`, `:=`
    /// or an inequality's sign between sides, `,` between items, or nothing.
    private func rank(_ offset: Int) -> Int {
        switch nodes[offset].kind {
        case .comma: 3
        case .equals, .defines, .comparison: 2
        case .plus, .minus: offset > 0 && nodes[offset - 1].kind.endsAnOperand ? 1 : 0
        default: 0
        }
    }

    /// The run around `run` that holds no node splitting the row at `rank`
    /// or above, or `nil` when `run` holds one.
    private func unit(_ run: Range<Int>, splitAt level: Int) -> Range<Int>? {
        guard !run.contains(where: { rank($0) >= level }) else { return nil }
        var (lower, upper) = (run.lowerBound, run.upperBound)
        while lower > 0, rank(lower - 1) < level { lower -= 1 }
        while upper < nodes.count, rank(upper) < level { upper += 1 }
        return lower..<upper
    }

    private func splits(_ run: Range<Int>, at level: Int) -> Bool { run.contains { rank($0) == level } }

    /// The run that deleting `run` removes. A term of a sum goes with the
    /// operator that joins it to the term before it, or, for the first term,
    /// with the `+` after it, so what is left still reads; a `−` after a
    /// first term stays, as the sign of the term after it, since removing it
    /// would change that term's sign, unless that term has a sign of its
    /// own: `x − −3` less `x` is `3`, as `−(−3)` is. Any other run is
    /// removed as it is.
    func deleted(_ run: Range<Int>) -> Range<Int> {
        guard levels(around: run).contains(where: { $0.0 == run && $0.1 == "term" }) else { return run }
        if run.lowerBound > 0, rank(run.lowerBound - 1) == 1 { return run.lowerBound - 1..<run.upperBound }
        guard run.upperBound < nodes.count, rank(run.upperBound) == 1 else { return run }
        if nodes[run.upperBound].kind == .plus { return run.lowerBound..<run.upperBound + 1 }
        if run.upperBound + 1 < nodes.count, nodes[run.upperBound + 1].kind == .minus {
            return run.lowerBound..<run.upperBound + 2
        }
        return run
    }

    /// The levels around `run`, narrowest first, not counting the whole row.
    func levels(around run: Range<Int>) -> [(Range<Int>, String)] {
        var levels = operandLevels(around: run)
        if let item = unit(run, splitAt: 3) {
            if let side = unit(run, splitAt: 2) {
                if let term = unit(run, splitAt: 1), splits(side, at: 1) { levels.append((term, "term")) }
                if splits(item, at: 2) {
                    levels.append((side, name(ofSide: side, in: item)))
                }
            }
            if item.count < nodes.count { levels.append((item, role == .argument ? "argument" : "item")) }
        }
        return levels
    }

    /// A side's name in a breadcrumb: the left, the right, or, between the two
    /// signs of a chain, the middle.
    private func name(ofSide side: Range<Int>, in item: Range<Int>) -> String {
        guard side.upperBound < item.upperBound else { return "right side" }
        return side.lowerBound > item.lowerBound ? "middle" : "left side"
    }

    /// A call's name in a breadcrumb: the function's, or a power when it is
    /// the power of the call that is read.
    private func name(ofCall call: Range<Int>) -> String {
        if case .power = nodes[call.upperBound - 1].kind { return nodes[call.upperBound - 1].kind.levelName }
        if case .name(let name) = nodes[call.lowerBound].kind { return name.text }
        return "selection"
    }

    /// The call around `run`, if one is. The number around `run`, if `run` is part of one, with the degree
    /// mark after it, if one follows, and the operand with the factorial
    /// marks after it, if any follow.
    private func operandLevels(around run: Range<Int>) -> [(Range<Int>, String)] {
        var levels: [(Range<Int>, String)] = []
        var operand = run
        if !run.isEmpty,
            let call = calls.first(where: { $0.contains(run.lowerBound) && run.upperBound <= $0.upperBound })
        {
            operand = call
            levels.append((call, name(ofCall: call)))
        }
        if !run.isEmpty, run.allSatisfy({ nodes[$0].kind.isPartOfANumber }) {
            var (lower, upper) = (run.lowerBound, run.upperBound)
            while lower > 0, nodes[lower - 1].kind.isPartOfANumber { lower -= 1 }
            while upper < nodes.count, nodes[upper].kind.isPartOfANumber { upper += 1 }
            operand = lower..<upper
            levels.append((operand, "number"))
            if upper < nodes.count, case .degree = nodes[upper].kind {
                operand = lower..<upper + 1
                levels.append((operand, "angle"))
            }
        }
        let last = operand.isEmpty ? nil : nodes[operand.upperBound - 1].kind
        // A mark alone, as a tap on it gives, is not the operand before it.
        if run.count == 1 || !levels.isEmpty, let last, last.endsAnOperand, last != .factorial,
            last != .degree || !levels.isEmpty
        {
            var upper = operand.upperBound
            while upper < nodes.count, case .factorial = nodes[upper].kind { upper += 1 }
            if upper > operand.upperBound { levels.append((operand.lowerBound..<upper, "factorial")) }
        }
        return levels
    }
}

extension NodeKind {
    /// Whether an operand can end with this node, so a `+` or `−` after it
    /// joins two terms rather than signs what follows.
    var endsAnOperand: Bool {
        switch self {
        case .digit, .decimalPoint, .name, .constant, .factorial, .degree: true
        case .plus, .minus, .times, .divide, .equals, .defines, .comparison, .comma: false
        default: !slots.isEmpty
        }
    }
}
