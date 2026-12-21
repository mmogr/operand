@testable import ExpressionCore

/// A line of text the tests write a tree in, so a case reads as the maths it
/// holds. A digit, `.`, `+`, `-`, `*`, `/`, `=`, `:=`, `!` and `,` are one
/// node each, and so is each letter, as a one-letter name. `π`, `ℯ`, `ⅈ` and
/// `∞` are the four constants. A template is `@` and its
/// name, with its slots in brackets, split by `;`, in reading order:
///
///     @frac(x+1;2)   @pow(x;2)   @sqrt(x)   @root(3;x)   @abs(x)   @br(x)
///     @int(x;x)   @int(0;1;x;x)   @sum(k;1;n;k)   @prod(k;1;n;k)
///     @lim(x;0;x)   @diff(x;x)
///
/// Any other name after `@` is a function, as `@sin(x)`. Identities come
/// from one source in reading order, a template before what its slots hold.
struct TreeNotation {
    private var text: [Character]
    private var position = 0
    private let ids: IdentitySource

    /// The tree `text` writes, with identities from `ids`.
    static func tree(_ text: String, ids: IdentitySource) throws -> ExpressionTree {
        var reader = TreeNotation(text: Array(text), ids: ids)
        let root = try reader.slot()
        guard reader.position == reader.text.count else { throw NotationError(text: text, position: reader.position) }
        return try ExpressionTree(root: root)
    }

    /// The tree `text` writes, with identities counted from 1.
    static func tree(_ text: String) throws -> ExpressionTree {
        try tree(text, ids: IdentitySource())
    }

    private mutating func slot() throws -> Slot {
        var nodes: [Node] = []
        while position < text.count, text[position] != ";", text[position] != ")" {
            nodes.append(try node())
        }
        return Slot(nodes)
    }

    private mutating func node() throws -> Node {
        let character = text[position]
        position += 1
        let id = try ids.make()
        let atoms: [Character: NodeKind] = [
            ".": .decimalPoint, "+": .plus, "-": .minus, "*": .times, "/": .divide, "=": .equals, "!": .factorial,
            ",": .comma, "π": .constant(.pi), "ℯ": .constant(.euler), "ⅈ": .constant(.imaginaryUnit),
            "∞": .constant(.infinity),
        ]
        if let value = character.wholeNumberValue, let digit = Digit(value) {
            return Node(id: id, kind: .digit(digit))
        }
        if let atom = atoms[character] { return Node(id: id, kind: atom) }
        if character == ":", position < text.count, text[position] == "=" {
            position += 1
            return Node(id: id, kind: .defines)
        }
        if character.isLetter, let name = Name(String(character)) { return Node(id: id, kind: .name(name)) }
        guard character == "@" else { throw NotationError(text: String(text), position: position - 1) }
        let word = String(text[position...].prefix { $0.isLetter })
        position += word.count
        return Node(id: id, kind: try template(word, slots: try slots()))
    }

    private mutating func slots() throws -> [Slot] {
        guard position < text.count, text[position] == "(" else {
            throw NotationError(text: String(text), position: position)
        }
        var slots: [Slot] = []
        repeat {
            position += 1
            slots.append(try slot())
        } while position < text.count && text[position] == ";"
        guard position < text.count, text[position] == ")" else {
            throw NotationError(text: String(text), position: position)
        }
        position += 1
        return slots
    }

    private func template(_ word: String, slots: [Slot]) throws -> NodeKind {
        let roles: [String: (KindTag, [SlotRole])] = [
            "frac": (.fraction, [.numerator, .denominator]), "pow": (.power, [.base, .exponent]),
            "sqrt": (.root, [.radicand]), "root": (.root, [.index, .radicand]), "abs": (.absoluteValue, [.contents]),
            "br": (.brackets, [.contents]), "sum": (.sum, [.variable, .lowerLimit, .upperLimit, .body]),
            "prod": (.product, [.variable, .lowerLimit, .upperLimit, .body]),
            "lim": (.limit, [.variable, .target, .body]), "diff": (.derivative, [.variable, .body]),
        ]
        let parts: NodeParts
        if word == "int" {
            let integral: [SlotRole] =
                slots.count == 4 ? [.lowerLimit, .upperLimit, .integrand, .variable] : [.integrand, .variable]
            parts = NodeParts(tag: .integral, payload: .nothing, slots: Array(zip(integral, slots)))
        } else if let (tag, names) = roles[word], names.count == slots.count {
            parts = NodeParts(tag: tag, payload: .nothing, slots: Array(zip(names, slots)))
        } else if let name = Name(word), roles[word] == nil, slots.count == 1 {
            parts = NodeParts(tag: .function, payload: .name(name), slots: [(.argument, slots[0])])
        } else {
            throw NotationError(text: String(text), position: position)
        }
        return try NodeKind(parts)
    }
}

/// Text the notation does not read, and where.
struct NotationError: Error, CustomStringConvertible {
    let text: String
    let position: Int

    var description: String { "the notation does not read \(text) at character \(position)" }
}
