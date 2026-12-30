/// The operand before a cursor: what a key such as the power key takes into
/// its template, so `x` and then that key gives `x` to an empty power, and
/// `12` gives `12` to it, not `1` times `2` to it.
///
/// The operand is, in this order:
///
/// 1. the longest run of digits and decimal points ending at the cursor;
/// 2. else, when the node before the cursor is a name, a constant or a
///    template (brackets included), that node;
/// 3. else, when the node before the cursor is a factorial or a degree
///    mark, the marks with the operand before them, so `5!`, `x!!` and
///    `30°` are each one operand; marks with no operand before them give
///    none;
/// 4. else nothing: at the start of the row, or after an operator, `=`,
///    `:=`, an inequality's sign or a comma.
///
/// This is a rule about keys, and the one place an edit looks at what a run
/// of a row is. What a row means is reading's to decide (issue #89), and
/// the two must agree on where a number ends.
extension ExpressionTree {
    /// The operand before `cursor`, as a run of the cursor's row ending at
    /// the cursor, empty when there is none; `nil` if the cursor names no
    /// place in the tree.
    public func operand(before cursor: Cursor) -> Selection? {
        guard contains(cursor), let row = slot(cursor.slot)?.nodes else { return nil }
        return Selection(slot: cursor.slot, range: Self.operandStart(in: row, before: cursor.offset)..<cursor.offset)
    }

    /// Where the operand ending at `end` starts in `row`: `end` when there
    /// is none. It steps back over factorial and degree marks with a loop,
    /// so a row of thousands of marks takes no more stack than one.
    private static func operandStart(in row: [Node], before end: Int) -> Int {
        var base = end
        while base > 0, Self.isMark(row[base - 1].kind) { base -= 1 }
        var start = base
        while start > 0, row[start - 1].kind.isPartOfANumber { start -= 1 }
        if base > 0, Self.isWhole(row[base - 1].kind) { start = base - 1 }
        return start == base ? end : start
    }

    /// A factorial or a degree mark, which ends the operand before it.
    private static func isMark(_ kind: NodeKind) -> Bool {
        switch kind {
        case .factorial, .degree: true
        default: false
        }
    }

    /// A name, a constant or a template: one node that is an operand whole.
    private static func isWhole(_ kind: NodeKind) -> Bool {
        switch kind {
        case .name, .constant, .fraction, .power, .root, .function, .absoluteValue, .brackets, .integral, .sum,
            .product, .limit, .derivative, .matrix, .system:
            true
        case .digit, .decimalPoint, .plus, .minus, .times, .divide, .equals, .defines, .comparison, .factorial, .degree,
            .comma:
            false
        }
    }
}
