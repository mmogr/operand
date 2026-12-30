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
    /// for a sine, `π`, `ℯ` and `ⅈ` for those constants, `~` for backspace, and `>` for the next slot.
    static func tree(_ keys: String) throws -> ExpressionTree {
        var line = Edited(tree: .empty, cursor: Cursor(slot: .root, offset: 0), ids: IdentitySource())
        for key in keys { try line.press(key) }
        return line.tree
    }

    /// A line as its keys leave it, with its cursor and the source of its
    /// nodes' identities.
    struct Edited {
        var tree: ExpressionTree
        var cursor: Cursor
        let ids: IdentitySource

        mutating func press(_ key: Character) throws {
            switch key {
            case ")": cursor = try Keyed.found(tree.leavingBrackets(cursor), for: key)
            case ">": cursor = try Keyed.found(tree.moving(cursor, .nextSlot), for: key)
            default:
                let edited = try tree.applying(try Keyed.edit(key), at: cursor, ids: ids)
                (tree, cursor) = (edited.tree, edited.cursor)
            }
        }
    }

    private static let edits: [Character: Edit] = [
        "+": .insert(.plus), "-": .insert(.minus), "*": .insert(.times), "/": .insert(.divide),
        "!": .insert(.factorial), ",": .insert(.comma), "=": .insert(.equals), "<": .insert(.comparison(.less)),
        ":": .insert(.defines),
        "(": .insertTemplate(.brackets), "^": .insertTemplateOverOperand(.power), "√": .insertTemplate(.squareRoot),
        "Σ": .insertTemplate(.sum), "∂": .insertTemplate(.derivative), "∫": .insertTemplate(.integral),
        "→": .insertTemplate(.limit), "#": .insertTemplate(.definiteIntegral),
        "$": .insertTemplate(.function(Name("sin")!)), "~": .backspace,
        "π": .insert(.constant(.pi)), "ℯ": .insert(.constant(.euler)), "ⅈ": .insert(.constant(.imaginaryUnit)),
    ]

    private static func edit(_ key: Character) throws -> Edit {
        if let edit = edits[key] { return edit }
        if let digit = key.wholeNumberValue.flatMap(Digit.init) { return .insert(.digit(digit)) }
        return .insert(.name(try found(Name(String(key)), for: key)))
    }

    /// A character that is no key, or a key that does nothing where it is.
    struct NotTyped: Error, CustomStringConvertible {
        let key: Character

        var description: String { "\(key) cannot be typed there" }
    }

    private static func found<Value>(_ value: Value?, for key: Character) throws -> Value {
        guard let value else { throw NotTyped(key: key) }
        return value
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

extension Worksheet {
    /// The worksheet with `keys` typed on the line `id` from `place`, or from
    /// its end, each key an edit of the line, as the app makes it.
    func pressing(_ keys: String, on id: LineID, from place: Cursor? = nil) throws -> Worksheet {
        var typed = self
        let tree = try #require(line(id)).expression
        let start = try #require(place ?? tree.places.last)
        var line = Keyed.Edited(tree: tree, cursor: start, ids: IdentitySource(after: tree))
        for key in keys {
            try line.press(key)
            if line.tree != typed.line(id)?.expression { typed = try typed.applying(.editLine(id, line.tree)) }
            line.tree = try #require(typed.line(id)).expression
        }
        return typed
    }

    /// The worksheet with a new line at `index` of its last section, or at its
    /// end, for each of `lines`, each key of it an edit.
    func pressing(_ lines: [String], at index: Int? = nil) throws -> Worksheet {
        try lines.reduce(self) { worksheet, keys in
            let section = try #require(worksheet.sections.last)
            let place = index ?? section.lines.count
            let started = try worksheet.applying(
                .insertLine(.empty, origin: nil, section: section.id, index: place))
            return try started.pressing(keys, on: try #require(started.sections.last).lines[place].id)
        }
    }
}
