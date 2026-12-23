/// The side a limit is taken from, when it is taken from one: from the
/// left, through numbers below its target, or from the right, through
/// numbers above it.
///
/// It is typed and drawn as it is written by hand, a raised − or + after
/// the target: `x → 0⁻`, `x → −2⁺`, `x → a + 1⁺`. In the tree that is the
/// target slot ending in a power whose exponent is a lone minus or plus,
/// which reads as nothing else, so no kind of node, no slot and no key is
/// its own. The power key raises the sign over the operand before it, so
/// the power holds the last operand of the target; the sign names the side
/// for the whole slot all the same, and what is approached is the slot as
/// it reads without the sign (`TreeReader.approached`). A limit whose
/// target ends otherwise is taken from both sides.
public enum LimitSide: Hashable, Sendable {
    case left
    case right

    /// The sign raised after the target.
    var sign: NodeKind {
        switch self {
        case .left: .minus
        case .right: .plus
        }
    }

    /// The head of a limit taken from this side.
    var head: Head {
        switch self {
        case .left: .limitFromLeft
        case .right: .limitFromRight
        }
    }
}

extension Head {
    /// The side a limit of this head is taken from; `nil` for a limit from
    /// both sides, and for any other head.
    var limitSide: LimitSide? {
        switch self {
        case .limitFromLeft: .left
        case .limitFromRight: .right
        default: nil
        }
    }

    /// Whether the head is a limit, from both sides or from one.
    public var isLimit: Bool { self == .limit || limitSide != nil }
}

/// A limit's target that names a side: the power the target slot ends in,
/// what comes before it there, the power's base, and the side.
struct SidedTarget {
    let power: Node
    let before: [Node]
    let base: Slot
    let side: LimitSide

    /// Whether the power's base is one operand, a number, a name, a constant
    /// or a template: it then reads in the target's row as it would with no
    /// sign after it. A base that is more is one unit, as it is drawn in
    /// brackets.
    var baseIsOneOperand: Bool {
        if base.nodes.count == 1 {
            switch base.nodes[0].kind {
            case .plus, .minus, .times, .divide, .equals, .defines, .comparison, .factorial, .degree, .comma:
                return false
            default: return true
            }
        }
        return !base.nodes.isEmpty
            && base.nodes.allSatisfy {
                switch $0.kind {
                case .digit, .decimalPoint: true
                default: false
                }
            }
    }

    /// The target's row with no sign after it, as it is spoken where the
    /// line does not read.
    var approached: Slot { Slot(before + base.nodes) }
}

extension Slot {
    /// This slot as a limit's target that names a side; `nil` for any other
    /// target.
    var sidedTarget: SidedTarget? {
        guard let last = nodes.last, case .power(let base, let exponent) = last.kind, exponent.nodes.count == 1
        else { return nil }
        let side: LimitSide
        switch exponent.nodes[0].kind {
        case .minus: side = .left
        case .plus: side = .right
        default: return nil
        }
        return SidedTarget(power: last, before: Array(nodes.dropLast()), base: base, side: side)
    }
}
