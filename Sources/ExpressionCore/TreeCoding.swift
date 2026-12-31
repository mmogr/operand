import Foundation

/// The encoded form of a tree: JSON, in one canonical spelling, which the app
/// writes and reads and which is not for editing by hand.
///
///     {"version":1,"root":[node,...]}
///     {"id":4,"kind":"fraction","numerator":[node,...],"denominator":[]}
///     {"id":5,"kind":"digit","digit":7}
///     {"id":6,"kind":"function","name":"sin","argument":[node,...]}
///     {"id":7,"kind":"constant","constant":"pi"}
///     {"id":8,"kind":"system","row.0":[node,...],"row.1":[]}
///
/// A slot that is present and empty is `[]`; a slot a template has left
/// out, such as a square root's index, has no key. `CanonicalWriter` says
/// how each tree is spelt, so one tree has exactly one sequence of bytes.
///
/// The reader refuses more than `maximumEncodedBytes` before it parses
/// anything. It reads the version first, and refuses a tree from any other
/// version before anything else in it. It then refuses, by name, a key,
/// kind, role or constant the version does not have, a slot a kind always
/// has that is missing, as a second row of a system, one integral limit, a
/// matrix cell or a system's row past the bounds,
/// a bad digit or name, and a tree
/// that is not well formed, which covers identities, depth and size. Last,
/// it writes what it read and refuses the bytes unless they are what it
/// would have written: so a duplicate key, white space, keys in another
/// order, a number spelt `1.0` or `1e0`, an escape, and an encoding other
/// than UTF-8 are all refused, by one rule.
///
/// Versions: until the app's first release, version 1 may gain a kind, a
/// constant or a slot that no case of `fixtures/expression-trees.tsv` uses,
/// in the change that adds it, and the fixture gains cases for it. The bytes
/// of a case already in the fixture never change without a new version, and
/// `ExpressionTreeTests` holds each case to a pinned fingerprint. After the
/// first release every change to the form is a new version, and a reader
/// goes on reading every earlier one.
extension ExpressionTree {
    /// The version of the encoded form this code writes and reads.
    public static let encodingVersion = 1

    /// The most bytes a tree's encoded form can take. No node is written in
    /// more than 199 bytes with its comma; the longest, a function named
    /// with `Name.maximumLength` Greek letters and a ten-digit identity,
    /// takes 124. A matrix takes at most 40 bytes and 15 for each cell
    /// (`,"cell.9.9":[]`), and counts one node for each cell as well as its
    /// own; a system's rows are counted and written so too, in 12 bytes each. So
    /// `maximumNodes` nodes fit with room to spare, and longer bytes
    /// are refused before they are parsed.
    public static let maximumEncodedBytes = 2_000_000

    /// The tree in its encoded form.
    public var encoded: [UInt8] { Array(encodedText.utf8) }

    /// The encoded form as text.
    var encodedText: String {
        var writer = CanonicalWriter()
        writer.write(self)
        return writer.text
    }

    /// The tree `bytes` encode, or the refusal that says why there is none.
    public init(encoded bytes: [UInt8]) throws(TreeDecodingError) {
        guard bytes.count <= Self.maximumEncodedBytes else { throw .tooManyBytes(bytes.count) }
        let tree: ExpressionTree
        do {
            tree = try JSONDecoder().decode(Reading.self, from: Data(bytes)).tree
        } catch let refusal as TreeDecodingError {
            throw refusal
        } catch {
            throw .unreadable
        }
        guard tree.encoded == bytes else { throw .notCanonical }
        self = tree
    }
}

/// A tree is `Codable` as one string, its encoded form, so a document that
/// holds trees reads each with the same reader and the same refusals.
extension ExpressionTree: Codable {
    public init(from decoder: any Decoder) throws {
        try self.init(encoded: Array(try decoder.singleValueContainer().decode(String.self).utf8))
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(encodedText)
    }
}

/// What the JSON decoder reads, before the bytes are compared.
private struct Reading: Decodable {
    let tree: ExpressionTree

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingName.self)
        let version = try container.decode(Int.self, forKey: "version")
        guard version == ExpressionTree.encodingVersion else { throw TreeDecodingError.unsupportedVersion(version) }
        try container.refuseKeys(except: ["version", "root"], in: "tree")
        var root = try container.nestedUnkeyedContainer(forKey: "root")
        tree = ExpressionTree(unchecked: try NodeReader.slot(&root))
        if let malformation = tree.malformation { throw TreeDecodingError.malformed(malformation) }
    }
}

/// Reads the nodes of a slot and what they hold. The bounds are checked
/// once the tree is read, by `malformation`: JSON's own limit of 512 levels
/// stops a file before this reader nests deeper than a 512 KB stack holds,
/// which `TreeBoundsTests` checks with a file 250 templates deep.
private enum NodeReader {
    private typealias Fields = KeyedDecodingContainer<CodingName>

    /// The slot a container holds.
    static func slot(_ container: inout any UnkeyedDecodingContainer) throws -> Slot {
        var nodes: [Node] = []
        while !container.isAtEnd {
            nodes.append(try node(container.nestedContainer(keyedBy: CodingName.self)))
        }
        return Slot(nodes)
    }

    private static func node(_ container: Fields) throws -> Node {
        let id = NodeID(try container.decode(Int.self, forKey: "id"))
        let kind = try container.decode(String.self, forKey: "kind")
        guard let tag = KindTag(rawValue: kind) else { throw TreeDecodingError.unknownKind(kind) }
        let (payload, key) = try Self.payload(of: tag, in: container)
        var slots: [(role: SlotRole, slot: Slot)] = []
        for name in container.allKeys.map(\.stringValue).sorted() where !["id", "kind", key].contains(name) {
            guard let role = SlotRole(key: name) else { throw TreeDecodingError.unexpectedKey(name, place: kind) }
            var nested = try container.nestedUnkeyedContainer(forKey: CodingName(name))
            slots.append((role, try slot(&nested)))
        }
        return Node(id: id, kind: try NodeKind(NodeParts(tag: tag, payload: payload, slots: slots)))
    }

    /// What a node of this kind holds that is not a slot, and its key, or
    /// `nil` for a kind that holds nothing else.
    private static func payload(of tag: KindTag, in container: Fields) throws -> (NodeParts.Payload, String?) {
        switch tag {
        case .digit:
            let value = try container.decode(Int.self, forKey: "digit")
            guard let digit = Digit(value) else { throw TreeDecodingError.invalidDigit(value) }
            return (.digit(digit), "digit")
        case .name, .function:
            let text = try container.decode(String.self, forKey: "name")
            guard let name = Name(text) else { throw TreeDecodingError.invalidName(text) }
            return (.name(name), "name")
        case .constant:
            let text = try container.decode(String.self, forKey: "constant")
            guard let constant = Constant(rawValue: text) else { throw TreeDecodingError.unknownConstant(text) }
            return (.constant(constant), "constant")
        case .decimalPoint, .plus, .minus, .times, .divide, .equals, .defines, .less, .greater, .lessOrEqual,
            .greaterOrEqual, .factorial, .degree, .comma,
            .fraction,
            .power,
            .root, .absoluteValue, .brackets, .integral, .sum, .product, .limit, .derivative, .matrix, .system:
            return (.nothing, nil)
        }
    }
}
