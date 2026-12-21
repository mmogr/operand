@testable import ExpressionCore

extension TreeNotation {
    /// The tree in the notation, with `|` where the cursor is; the inverse of
    /// `place(_:)` and `tree(_:)`, so a failed case shows the place it reached.
    static func text(_ tree: ExpressionTree, cursor: Cursor? = nil) -> String {
        text(tree.root, in: .root, cursor: cursor)
    }

    private static func text(_ slot: Slot, in reference: SlotReference, cursor: Cursor?) -> String {
        var text = ""
        for (offset, node) in slot.nodes.enumerated() {
            if cursor == Cursor(slot: reference, offset: offset) { text += "|" }
            text += self.text(node, cursor: cursor)
        }
        if cursor == Cursor(slot: reference, offset: slot.nodes.count) { text += "|" }
        return text
    }

    // One case per kind, with no `default`, so a new kind is written before
    // this compiles; the lint counts each case as a branch.
    // swiftlint:disable:next cyclomatic_complexity
    private static func text(_ node: Node, cursor: Cursor?) -> String {
        let slots = node.kind.slots.map { text($0.slot, in: .slot($0.role, template: node.id), cursor: cursor) }
        let template = "(" + slots.joined(separator: ";") + ")"
        switch node.kind {
        case .digit(let digit): return String(digit.value)
        case .decimalPoint: return "."
        case .name(let name): return name.text
        case .constant(.pi): return "π"
        case .constant(.euler): return "ℯ"
        case .constant(.imaginaryUnit): return "ⅈ"
        case .constant(.infinity): return "∞"
        case .plus: return "+"
        case .minus: return "-"
        case .times: return "*"
        case .divide: return "/"
        case .equals: return "="
        case .defines: return ":="
        case .factorial: return "!"
        case .comma: return ","
        case .fraction: return "@frac" + template
        case .power: return "@pow" + template
        case .root(let index, _): return (index == nil ? "@sqrt" : "@root") + template
        case .function(let name, _): return "@" + name.text + template
        case .absoluteValue: return "@abs" + template
        case .brackets: return "@br" + template
        case .integral: return "@int" + template
        case .sum: return "@sum" + template
        case .product: return "@prod" + template
        case .limit: return "@lim" + template
        case .derivative: return "@diff" + template
        }
    }
}
