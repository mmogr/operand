import ExpressionCore
import Testing

@testable import Worksheet

/// Lines for the tests typed a key at a time, so a name and brackets are
/// held as the keypad makes them, and not as the function template a
/// structure is written with (`Typed`).
enum Keyed {
    /// The tree after a key for each character: a digit, a letter, `+`, `-`,
    /// `*`, `/`, `!`, `,`, `=`, `<`, `:` for `:=`, `(`, `)`, `^` for a power, `√`,
    /// `Σ`, `∂` for a derivative, `∫` for an integral, `#` for a definite one, `→` for a limit, `$`
    /// for a sine, and `>` for the next slot.
    static func tree(_ keys: String) throws -> ExpressionTree {
        let ids = IdentitySource()
        var (tree, cursor) = (ExpressionTree.empty, Cursor(slot: .root, offset: 0))
        for key in keys {
            switch key {
            case ")": cursor = try #require(tree.leavingBrackets(cursor))
            case ">": cursor = try #require(tree.moving(cursor, .nextSlot))
            default:
                let edited = try tree.applying(try edit(key), at: cursor, ids: ids)
                (tree, cursor) = (edited.tree, edited.cursor)
            }
        }
        return tree
    }

    private static let edits: [Character: Edit] = [
        "+": .insert(.plus), "-": .insert(.minus), "*": .insert(.times), "/": .insert(.divide),
        "!": .insert(.factorial), ",": .insert(.comma), "=": .insert(.equals), "<": .insert(.comparison(.less)),
        ":": .insert(.defines),
        "(": .insertTemplate(.brackets), "^": .insertTemplateOverOperand(.power), "√": .insertTemplate(.squareRoot),
        "Σ": .insertTemplate(.sum), "∂": .insertTemplate(.derivative), "∫": .insertTemplate(.integral),
        "→": .insertTemplate(.limit), "#": .insertTemplate(.definiteIntegral),
        "$": .insertTemplate(.function(Name("sin")!)),
    ]

    private static func edit(_ key: Character) throws -> Edit {
        if let edit = edits[key] { return edit }
        if let digit = key.wholeNumberValue.flatMap(Digit.init) { return .insert(.digit(digit)) }
        return .insert(.name(try #require(Name(String(key)))))
    }
}

extension Worksheet {
    /// The worksheet with a line typed key by key for each of `lines` at the
    /// end of its last section, once the native arithmetic has worked out
    /// what it can.
    func keying(_ lines: String...) async throws -> Worksheet {
        var typed = self
        for keys in lines {
            let section = typed.sections[typed.sections.count - 1]
            typed = try typed.applying(
                .insertLine(try Keyed.tree(keys), origin: nil, section: section.id, index: section.lines.count))
        }
        return await typed.settled
    }
}
