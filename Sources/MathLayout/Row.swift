import ExpressionCore

/// A slot's row, set left to right on one baseline with TeX's spacing
/// between its nodes (The TeXbook, chapter 18 and Appendix G, rules 5 and
/// 20), and an empty slot set as a box of fixed size.
enum Row {
    /// TeX's thin, medium and thick spaces, 3, 4 and 5 mu, where a mu is an
    /// eighteenth of an em.
    static let thin = 3.0 / 18
    static let medium = 4.0 / 18
    static let thick = 5.0 / 18

    /// The box an empty slot is drawn as, in ems: layout's own size, not
    /// the font's, so an empty slot is the same box in every font.
    static let emptySlot = Extent(width: 0.5, ascent: 0.625, descent: 0)

    /// The row of `kinds`, whose fragments are `children`, set in `style`.
    static func fragment(_ kinds: [NodeKind], _ children: [Extent], style: Style, font: FontMetrics) -> Fragment {
        let size = style.size(font.constants)
        guard !kinds.isEmpty else {
            let box = emptySlot.scaled(size)
            let frame = Rect(left: 0, top: -box.ascent, width: box.width, height: box.ascent + box.descent)
            return Fragment(
                width: box.width, ascent: box.ascent, descent: box.descent, offsets: [],
                pieces: [LocalPiece(kind: .emptySlot, frame: frame, baseline: 0, size: size)])
        }
        let classes = spacingClasses(kinds)
        var row = Fragment(width: 0, ascent: 0, descent: 0, offsets: [], pieces: [])
        for (index, child) in children.enumerated() {
            if index > 0 { row.width += space(classes[index - 1], classes[index], style: style) * size }
            row.offsets.append(Offset(across: row.width, down: 0))
            row.width += child.width
            row.ascent = max(row.ascent, child.ascent)
            row.descent = max(row.descent, child.descent)
        }
        return row
    }

    /// Each node's class for spacing. A binary operator first in its row,
    /// or after another binary operator, a relation or a comma, is spaced as
    /// ordinary, as a minus that negates is (rule 5); so is one before a
    /// relation, a factorial or a degree mark or a comma (rule 6). The tree does not say
    /// whether a minus negates; where it stands does. A big operator is not
    /// among what comes before in rule 5: a sum, a product, an integral and
    /// a limit hold their body inside their template, so what follows one
    /// follows its body, and `Σ k + 1` adds 1.
    static func spacingClasses(_ kinds: [NodeKind]) -> [SpacingClass] {
        var classes = kinds.map(\.spacingClass)
        for index in classes.indices where classes[index] == .binary {
            let before = index == 0 ? nil : classes[index - 1]
            let after = index + 1 < classes.count ? kinds[index + 1].spacingClass : nil
            if before == nil || [.binary, .relation, .punctuation].contains(before)
                || [.relation, .closing, .punctuation].contains(after)
            {
                classes[index] = .ordinary
            }
        }
        return classes
    }

    /// The space between a node of class `left` and one of class `right`,
    /// in ems at size 1, from TeX's table (The TeXbook, page 170). A space
    /// the table puts in parentheses is left out in a script. A big operator
    /// on the left is spaced as ordinary, as its body is its right end, and so
    /// is a function's name, as its brackets are.
    static func space(_ left: SpacingClass, _ right: SpacingClass, style: Style) -> Double {
        let left = left == .largeOperator ? SpacingClass.ordinary : left
        let (space, inScripts) =
            switch (left, right) {
            case (.ordinary, .largeOperator), (.closing, .largeOperator):
                (thin, true)
            case (.ordinary, .binary), (.binary, .ordinary), (.binary, .largeOperator), (.closing, .binary):
                (medium, false)
            case (.ordinary, .relation), (.relation, .ordinary), (.relation, .largeOperator), (.closing, .relation):
                (thick, false)
            case (.punctuation, .ordinary), (.punctuation, .largeOperator), (.punctuation, .relation),
                (.punctuation, .closing), (.punctuation, .punctuation):
                (thin, false)
            default: (0.0, true)
            }
        return style.isScript && !inScripts ? 0 : space
    }
}

/// TeX's classes of atom, as far as a row of the tree has them.
enum SpacingClass: Hashable {
    case ordinary
    /// TeX's Op: a big operator, and the name a function is written by, as `sin`.
    case largeOperator
    case binary
    case relation
    case closing
    case punctuation
}

extension NodeKind {
    var spacingClass: SpacingClass {
        switch self {
        case .digit, .decimalPoint, .name, .constant, .fraction, .root, .absoluteValue, .brackets, .derivative,
            .matrix, .system:
            .ordinary
        // A name set upright is TeX's `\sin`, and one letter, as f, is a letter.
        case .function(let name, _): name.functionStyle == .upright ? .largeOperator : .ordinary
        // `sin(x)²` begins as `sin(x)` does.
        case .power(let base, _): base.function.map(\.spacingClass) ?? .ordinary
        case .integral, .sum, .product, .limit: .largeOperator
        case .plus, .minus, .times, .divide: .binary
        case .equals, .defines, .comparison: .relation
        case .factorial, .degree: .closing
        case .comma: .punctuation
        }
    }
}

extension Slot {
    /// The one function this holds, if it holds that and nothing else.
    fileprivate var function: NodeKind? {
        guard nodes.count == 1, case .function = nodes[0].kind else { return nil }
        return nodes[0].kind
    }
}

extension Name {
    /// How a function of this name has it set before its brackets: upright, as
    /// `sin`, and one letter as the letter it is, as f.
    var functionStyle: GlyphStyle { text.count == 1 ? .italic : .upright }
}
