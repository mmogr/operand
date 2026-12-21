import ExpressionCore

/// When a slot with a side its template does not draw
/// (`NodeKind.undrawnSides`) is drawn in brackets: whenever what it holds
/// would read differently without them (ADR 0008).
///
/// - An undrawn start, a power's base: brackets unless the base is empty,
///   one number (a run of digits and decimal points), or one name, constant,
///   pair of brackets, absolute value or function. So `(x + 1)²`, `(-x)²`,
///   `(2x)²`, `(x²)³`, `(1/2)²` and `(5!)²` are bracketed, and `x²`, `12²`
///   and `sin(x)²` are not.
/// - An undrawn end, the body of a sum, a product, a limit or a derivative:
///   brackets when the row holds `+`, `-`, `×`, `÷`, `=`, `:=` or a comma
///   outside any template. So `Σ(k + 1)` is bracketed, and `Σ 2k` and
///   `Σ k²` are not: a body runs on through an implied product, as in
///   print.
///
/// The rule reads only the slot, never what stands beside the template, so
/// a slot's brackets do not come and go as the row around it is typed.
extension NodeKind {
    /// Whether the slot of `role` is drawn in brackets.
    func isBracketed(_ role: SlotRole, holding slot: Slot) -> Bool {
        undrawnSides.contains { $0.role == role && slot.needsBrackets(at: $0.side) }
    }
}

extension Slot {
    fileprivate func needsBrackets(at side: UndrawnSide) -> Bool {
        switch side {
        case .start: !isOneOperand
        case .end: nodes.contains { $0.kind.isOperator }
        }
    }

    /// Whether the row is empty, one number, or one node that is closed on
    /// both sides.
    private var isOneOperand: Bool {
        if nodes.allSatisfy({ $0.kind.isPartOfANumber }) { return true }
        guard nodes.count == 1 else { return false }
        switch nodes[0].kind {
        case .name, .constant, .brackets, .absoluteValue, .function, .matrix: return true
        case .digit, .decimalPoint, .plus, .minus, .times, .divide, .equals, .defines, .factorial, .degree, .comma,
            .fraction, .power, .root, .integral, .sum, .product, .limit, .derivative:
            return false
        }
    }
}

extension NodeKind {
    fileprivate var isPartOfANumber: Bool {
        switch self {
        case .digit, .decimalPoint: true
        case .name, .constant, .plus, .minus, .times, .divide, .equals, .defines, .factorial, .degree, .comma,
            .fraction, .power, .root, .function, .absoluteValue, .brackets, .integral, .sum, .product, .limit,
            .derivative, .matrix:
            false
        }
    }

    fileprivate var isOperator: Bool {
        switch self {
        case .plus, .minus, .times, .divide, .equals, .defines, .comma: true
        case .digit, .decimalPoint, .name, .constant, .factorial, .degree, .fraction, .power, .root, .function,
            .absoluteValue, .brackets, .integral, .sum, .product, .limit, .derivative, .matrix:
            false
        }
    }
}
