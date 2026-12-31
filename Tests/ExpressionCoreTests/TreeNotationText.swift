@testable import ExpressionCore

extension TreeNotation {
    /// The tree in the notation, with `|` where the cursor is, or `{` and
    /// `}` around the selection; the inverse of `place(_:)`, `selection(_:)`
    /// and `tree(_:)`, so a failed case shows the place it reached.
    static func text(_ tree: ExpressionTree, cursor: Cursor? = nil, selection: Selection? = nil) -> String {
        text(tree.root, in: .root, marks: Marks(cursor: cursor, selection: selection))
    }

    /// Where the marks go.
    private struct Marks {
        let cursor: Cursor?
        let selection: Selection?

        func at(_ reference: SlotReference, _ offset: Int) -> String {
            var marks = ""
            if let selection, selection.slot == reference {
                if selection.range.upperBound == offset, !selection.range.isEmpty { marks += "}" }
                if selection.range.lowerBound == offset { marks += selection.range.isEmpty ? "{}" : "{" }
            }
            if cursor == Cursor(slot: reference, offset: offset) { marks += "|" }
            return marks
        }
    }

    private static func text(_ slot: Slot, in reference: SlotReference, marks: Marks) -> String {
        var text = ""
        for (offset, node) in slot.nodes.enumerated() {
            text += marks.at(reference, offset)
            text += self.text(node, marks: marks)
        }
        return text + marks.at(reference, slot.nodes.count)
    }

    // One case per kind, with no `default`, so a new kind is written before
    // this compiles; the lint counts each case as a branch.
    // swiftlint:disable:next cyclomatic_complexity
    private static func text(_ node: Node, marks: Marks) -> String {
        let slots = node.kind.slots.map { text($0.slot, in: .slot($0.role, template: node.id), marks: marks) }
        let template = "(" + slots.joined(separator: ";") + ")"
        switch node.kind {
        case .digit(let digit): return String(digit.value)
        case .decimalPoint: return "."
        case .name(let name): return name.text.count == 1 ? name.text : "'" + name.text + "'"
        case .constant(.pi): return "π"
        case .constant(.euler): return "ℯ"
        case .constant(.imaginaryUnit): return "ⅈ"
        case .constant(.infinity): return "∞"
        case .constant(.wholeNumber): return "ℤ"
        case .plus: return "+"
        case .minus: return "-"
        case .times: return "*"
        case .divide: return "/"
        case .equals: return "="
        case .defines: return ":="
        case .comparison(let comparison): return comparison.sign
        case .factorial: return "!"
        case .degree: return "°"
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
        case .matrix(let cells): return "@mat\(cells.size.rows)x\(cells.size.columns)" + template
        case .system: return "@sys" + template
        }
    }
}
