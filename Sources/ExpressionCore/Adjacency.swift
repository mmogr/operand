/// Which factors of a product cannot stand side by side: the rule the
/// writer follows when it puts `×` between two, and the spoken form when it
/// says "times", so `2·3²` is written `2×3²` and spoken "2 times 3 squared".
extension Structure {
    /// Whether `next`, written straight after this factor, would be refused
    /// or read otherwise, or is a matrix: what is drawn first in it being a
    /// number or a sign, or a fraction of two plain numbers after a number
    /// (`drawnFirst` follows powers' bases down), brackets after a name,
    /// typed or drawn round a power's base (`isBracketedAsABase`), or a
    /// matrix, where `×` says it is a product and not the matrix's name;
    /// and anything after an angle, so `30°×x` is not heard as a unit.
    func needsTimes(before next: Structure) -> Bool {
        if case .operation(.degrees, _) = self { return true }
        switch next.drawnFirst {
        case .whole, .decimal, .matrix: return true
        case .operation(.div, let held) where isNumber:
            if held.allSatisfy({ $0.isNumber && !$0.isNegativeNumber }) { return true }
        default: break
        }
        guard case .name = self else { return false }
        return next.startsWithBrackets
    }

    var isNumber: Bool {
        switch self {
        case .whole, .decimal: true
        default: false
        }
    }

    var isNegativeNumber: Bool {
        switch self {
        case .whole(let number), .decimal(let number, _): number.isNegative
        default: false
        }
    }

    /// What is drawn first when this is written as an operand: followed down
    /// through a factorial's operand, an angle's number, a power's base, a sum's first term and
    /// a product's first item where each is written with no brackets, and
    /// stopping at anything else, brackets included.
    private var drawnFirst: Structure {
        // What the part is written as: an operand, a term of a sum, or a row
        // of its own.
        enum Written {
            case operand
            case term
            case row
        }
        var (part, written) = (self, Written.operand)
        while true {
            switch (part, written) {
            case (.operation(.add, let held), .row): (part, written) = (held[0], .term)
            case (.operation(.mul, let held), .row), (.operation(.mul, let held), .term):
                (part, written) = (held[0], .operand)
            case (.operation(.factorial, let held), _) where !part.bracketsItsOperand:
                (part, written) = (held[0], .operand)
            case (.operation(.degrees, let held), _): (part, written) = (held[0], .operand)
            case (.operation(.pow, let held), _): (part, written) = (held[0], .row)
            default: return part
            }
        }
    }

    /// Whether this, written as an operand, is drawn with brackets first.
    private var startsWithBrackets: Bool {
        var part = self
        while true {
            switch part {
            case .operation(.add, _), .operation(.mul, _), .operation(.tuple, _): return true
            case .operation(.factorial, let held):
                if part.bracketsItsOperand { return true }
                part = held[0]
            case .operation(.pow, let held): return held[0].isBracketedAsABase
            default: return false
            }
        }
    }

    /// Whether a factorial writes its operand in brackets: anything but a
    /// number with no sign, a name, a constant or a template, and another
    /// factorial, since two marks in a row are refused.
    var bracketsItsOperand: Bool {
        guard case .operation(.factorial, let held) = self else { return false }
        switch held[0] {
        case .whole(let number), .decimal(let number, _): return number.isNegative
        case .name, .constant, .function: return false
        case .operation(let head, _):
            return head.comparison != nil
                || [.add, .mul, .equation, .define, .list, .system, .factorial].contains(head)
        case .matrix: return false
        }
    }
}
