/// Writes a tree in its encoded form, one way only: UTF-8, no white space,
/// the keys of the tree as `version` then `root`, the keys of a node as `id`,
/// `kind`, its digit, name or constant if it has one, then each slot it has
/// in reading order. Numbers are written in decimal with no sign and no
/// leading zero. No string needs an escape: kinds, roles and constants are
/// ASCII letters and dots, and a name's alphabet holds no quote, backslash
/// or control character.
struct CanonicalWriter {
    private(set) var text = ""

    mutating func write(_ tree: ExpressionTree) {
        append("{\"version\":\(ExpressionTree.encodingVersion),\"root\":")
        write(tree.root)
        append("}")
    }

    private mutating func write(_ slot: Slot) {
        append("[")
        for (index, node) in slot.nodes.enumerated() {
            if index > 0 { append(",") }
            write(node)
        }
        append("]")
    }

    private mutating func write(_ node: Node) {
        let parts = node.kind.parts
        append("{\"id\":\(node.id.value),\"kind\":\"\(parts.tag.rawValue)\"")
        switch parts.payload {
        case .nothing: break
        case .digit(let digit): append(",\"digit\":\(digit.value)")
        case .name(let name): append(",\"name\":\"\(name.text)\"")
        case .constant(let constant): append(",\"constant\":\"\(constant.rawValue)\"")
        }
        for (role, slot) in parts.slots {
            append(",\"\(role.key)\":")
            write(slot)
        }
        append("}")
    }

    private mutating func append(_ more: String) {
        text += more
    }
}
