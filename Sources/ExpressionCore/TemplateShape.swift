/// What each kind of template asks of an edit and of layout, listed once,
/// with no `default`, so the editor, layout and hit testing take it from
/// here rather than keeping lists of their own.
extension NodeKind {
    /// The slot a selection goes into when a template of this kind is
    /// inserted over it: what the template acts on, which is not always its
    /// first slot in reading order. A sum's first slot is its variable, and
    /// a selection becomes its body. `nil` for a kind with no slots.
    public var slotForSelection: SlotRole? {
        switch self {
        case .digit, .decimalPoint, .name, .constant, .plus, .minus, .times, .divide, .equals, .defines, .comparison,
            .factorial,
            .degree, .comma:
            nil
        case .fraction: .numerator
        case .power: .base
        case .root: .radicand
        case .function: .argument
        case .absoluteValue, .brackets: .contents
        case .integral: .integrand
        case .sum, .product, .limit, .derivative: .body
        case .matrix: .cell(row: 0, column: 0)
        case .system: .row(0)
        }
    }

    /// The slots with a side the template does not draw, and that side. A
    /// power draws where its base ends, with the raised exponent, and not
    /// where it starts: `1 + x²` could be a power of `x` or of `1 + x`. A
    /// sum, a product, a limit and a derivative draw where their body
    /// starts and not where it ends: `Σ(k) + 1` and `Σ(k + 1)` would draw
    /// alike. A slot with both sides undrawn is listed once for each side.
    ///
    /// Layout draws such a slot in brackets whenever what it holds would
    /// read differently without them, and draws the slot's cursor place on
    /// the undrawn side (its first place for a start, its last for an end)
    /// inside the brackets.
    public var undrawnSides: [(role: SlotRole, side: UndrawnSide)] {
        switch self {
        case .digit, .decimalPoint, .name, .constant, .plus, .minus, .times, .divide, .equals, .defines, .comparison,
            .factorial,
            .degree, .comma, .fraction, .root, .function, .absoluteValue, .brackets, .integral, .matrix,
            .system:
            []
        case .power: [(.base, .start)]
        case .sum, .product, .limit, .derivative: [(.body, .end)]
        }
    }
}

/// A side of a slot, in reading order.
public enum UndrawnSide: Hashable, Sendable {
    /// Where the slot's row starts.
    case start
    /// Where the slot's row ends.
    case end
}
