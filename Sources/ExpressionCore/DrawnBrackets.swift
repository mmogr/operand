/// When a power is drawn with brackets around its base, which the layout
/// draws and the reading must know of: `x + 1` raised to a power is drawn
/// `(x + 1)²`, whether or not the tree holds the brackets.
extension Slot {
    /// Whether the row is empty, one number, or one node that is closed on
    /// both sides: a power's base is drawn in brackets unless it is this.
    public var isOneOperand: Bool {
        if nodes.allSatisfy({ $0.kind.isPartOfANumber }) { return true }
        guard nodes.count == 1 else { return false }
        switch nodes[0].kind {
        case .name, .constant, .brackets, .absoluteValue, .function, .matrix: return true
        case .digit, .decimalPoint, .plus, .minus, .times, .divide, .equals, .defines, .comparison, .factorial, .degree,
            .comma,
            .fraction, .power, .root, .integral, .sum, .product, .limit, .derivative, .system:
            return false
        }
    }
}

extension Node {
    /// Whether the node is drawn with brackets first: a pair of brackets, or
    /// a power of one or whose base is drawn in brackets.
    var drawsBracketsFirst: Bool {
        switch kind {
        case .brackets: return true
        case .power(let base, _):
            guard base.isOneOperand else { return true }
            guard case .brackets = base.nodes.first?.kind else { return false }
            return true
        default: return false
        }
    }
}

extension Structure {
    /// Whether this, written as a power's base, is drawn in brackets, or is
    /// written with them, as a tuple is: anything the tree holds as more
    /// than `Slot.isOneOperand`.
    var isBracketedAsABase: Bool {
        switch self {
        case .whole, .decimal: isNegativeNumber
        case .name, .constant, .function, .matrix, .operation(.abs, _): false
        case .operation: true
        }
    }
}
