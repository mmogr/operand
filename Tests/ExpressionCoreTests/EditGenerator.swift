@testable import ExpressionCore

/// Edits drawn from a seeded generator: atoms, templates, templates over
/// the operand, the power of e, a side's sign, a call and backspace at the cursor, the same over a selection
/// anywhere in the tree, and cursor moves between them so the edits land
/// everywhere.
struct EditGenerator {
    enum Step {
        case atCursor(Edit)
        case overSelection(Edit, Selection)
        case move(CursorMove)
    }

    private var random: SeededGenerator

    init(seed: UInt64) {
        random = SeededGenerator(seed: seed)
    }

    static let atoms: [Atom] = [
        .digit(Digit(0)!), .digit(Digit(7)!), .decimalPoint, .name(Name("x")!), .name(Name("ab")!),
        .constant(.pi), .constant(.infinity), .plus, .minus, .times, .divide, .equals, .defines, .factorial, .degree,
        .comma, .comparison(.less), .comparison(.greater), .comparison(.lessOrEqual), .comparison(.greaterOrEqual),
    ]

    static let templates: [Template] = [
        .fraction, .power, .squareRoot, .root, .function(Name("sin")!), .absoluteValue, .brackets, .integral,
        .definiteIntegral, .sum, .product, .limit, .derivative, .matrix(MatrixSize(rows: 2, columns: 3)!),
        .matrix(MatrixSize(rows: 1, columns: 1)!),
    ]

    /// The edits that make a power with its base or its exponent filled, or a call.
    static let filled: [Edit] = [
        .insertPowerOfE, .nameSide(.left), .nameSide(.right), .insertCall(Name("f")!, argument: Name("x")!),
    ]

    mutating func atom() -> Atom {
        Self.atoms.randomElement(using: &random)!
    }

    /// The next step for `tree`.
    mutating func step(in tree: ExpressionTree) -> Step {
        switch Int.random(in: 0..<16, using: &random) {
        case 0..<4: return .atCursor(.insert(atom()))
        case 4: return .atCursor(.insertTemplate(Self.templates.randomElement(using: &random)!))
        case 5:
            return .overSelection(.insertTemplate(Self.templates.randomElement(using: &random)!), selection(in: tree))
        case 6: return .overSelection(.insert(atom()), selection(in: tree))
        case 7: return .atCursor(.insertTemplateOverOperand(Self.templates.randomElement(using: &random)!))
        case 11: return .atCursor(Self.filled.randomElement(using: &random)!)
        case 12: return .overSelection(Self.filled.randomElement(using: &random)!, selection(in: tree))
        case 8, 9: return .atCursor(.backspace)
        case 10: return .overSelection(.backspace, selection(in: tree))
        default: return .move(CursorMove.allCases.randomElement(using: &random)!)
        }
    }

    /// A run of any row of the tree, empty runs included.
    mutating func selection(in tree: ExpressionTree) -> Selection {
        var slots: [SlotReference] = [.root]
        tree.root.walk(in: .root) { node, _, _ in slots += node.kind.slots.map { .slot($0.role, template: node.id) } }
        let slot = slots.randomElement(using: &random)!
        let count = tree.slot(slot)!.nodes.count
        let lower = Int.random(in: 0...count, using: &random)
        return Selection(slot: slot, range: lower..<Int.random(in: lower...count, using: &random))
    }

    /// A place in the tree.
    mutating func place(in tree: ExpressionTree) -> Cursor {
        tree.places.randomElement(using: &random)!
    }
}

extension Template {
    var isMatrix: Bool { if case .matrix = self { true } else { false } }
}
