/// The encoded form of a structure: its version, and the structure in the
/// prefix lists of `fixtures/trial.json`, in one canonical spelling, UTF-8
/// with no white space.
///
///     {"version":1,"expression":["add","x",1]}
///
/// and inside it:
///
///     7  -12  "x"  ["constant","pi"]  ["add","x",1]  ["sin","x"]
///     ["decimal",150,2]  ["matrix",[1,2],[3,4]]
///
/// A whole number is a JSON number of any length, read as its digits and
/// never through a floating-point value. A name is a string. A list is a
/// head and its children: an operation of `Head`, `constant` and a
/// constant's spelling, `decimal` and its unscaled digits and scale, or
/// `matrix` and its rows; any other head is a function's name. Beside the
/// heads `fixtures/trial.json` uses (`add`, `mul`, `div`, `pow`, `sqrt`,
/// `eq`, `list`, `tuple`, `constant`, `matrix` and function names), the form
/// adds `decimal`, `root`, `abs`, `factorial`, `degrees`, `define`,
/// `integral`, `sum`, `product`, `limit` and `derivative`, and the constant
/// `i`, for what the tree holds and the trial does not, the constant
/// `whole-number`, which the engine gives and no key types, and `limit-left`
/// and `limit-right` for a limit from one side, and `lt`, `gt`, `le` and `ge`
/// for an inequality, each with another of them as its first child in a chain,
/// and `system` for equations, inequalities and chains that all hold at once,
/// and `matrix-of` for the unknown of a matrix equation. An answer alone has
/// `free`, `whole-number`, `where` and `ne` too, `["whole-number",1]` being what
/// the constant is in anything else (`EngineCases.swift` says where each stands).
///
/// Versions follow the tree's policy (`TreeCoding.swift`): until the app's
/// first release, version 1 may gain a head or a constant, and the bytes of
/// a case already in `fixtures/structures.tsv` never change within a
/// version, which `StructureCodingTests` pins.
///
/// The reader refuses more than `maximumEncodedBytes` before it reads,
/// another version before it reads the expression, and
/// a structure deeper than `maximumDepth` or longer than `maximumNodes` as
/// soon as it passes the bound, before building it. It then writes what it
/// read and refuses the bytes unless they are what it would have written.
extension Structure {
    /// The most levels of nesting, counting a matrix's rows as a level.
    public static let maximumDepth = 128
    /// The most numbers, names, constants and lists in a structure.
    public static let maximumNodes = 20_000
    /// The most bytes an encoded structure may take.
    public static let maximumEncodedBytes = 2_000_000
    /// The version of the encoded form this code writes and reads.
    public static let encodingVersion = 1

    /// The structure in its encoded form, or a refusal if it passes a bound,
    /// which is checked first, without calling itself.
    public func encoded() throws(StructureCodingError) -> [UInt8] {
        try checkBounds()
        var text = "{\"version\":\(Self.encodingVersion),\"expression\":"
        write(into: &text)
        return Array((text + "}").utf8)
    }

    /// The structure `bytes` encode, or the refusal that says why there is
    /// none.
    public init(encoded bytes: [UInt8]) throws(StructureCodingError) {
        guard bytes.count <= Self.maximumEncodedBytes else { throw .tooManyBytes(bytes.count) }
        var reader = StructureReader(bytes: bytes)
        let version = try reader.version()
        guard version == Self.encodingVersion else { throw .unsupportedVersion(version) }
        let structure = try reader.structure(depth: 1)
        try reader.end()
        guard try structure.encoded() == bytes else { throw .notCanonical }
        self = structure
    }

    /// The expression alone, as the encoded form writes it after
    /// `"expression":`, for a document that holds a structure among other
    /// things, such as a request to the engine. It refuses what `encoded()`
    /// refuses.
    public func encodedExpression() throws(StructureCodingError) -> [UInt8] {
        try checkBounds()
        var text = ""
        write(into: &text)
        return Array(text.utf8)
    }

    /// The structure whose expression starts at `start` in `bytes`, and the
    /// offset just after it. It is read as `init(encoded:)` reads one, with
    /// the same bounds on depth and nodes, and refused unless it is what
    /// `encodedExpression()` writes. The bytes around it are the caller's. The
    /// heads that stand in an answer alone (`Head.ofAnswers`) are read as those only
    /// in one `ofAnAnswer`, `ne` only where a statement stands.
    public static func decodeExpression(
        in bytes: [UInt8], at start: Int, ofAnAnswer: Bool = false
    ) throws(StructureCodingError) -> (
        structure: Structure, end: Int
    ) {
        var reader = StructureReader(bytes: bytes, position: start, isOfAnAnswer: ofAnAnswer)
        let structure = try reader.structure(depth: 1)
        guard try structure.encodedExpression()[...] == bytes[start..<reader.position] else { throw .notCanonical }
        return (structure, reader.position)
    }

    private func write(into text: inout String) {
        switch self {
        case .whole(let number): text += number.text
        case .decimal(let unscaled, let scale): text += "[\"decimal\",\(unscaled.text),\(scale)]"
        case .name(let name): text += "\"\(name.text)\""
        case .constant(let constant): text += "[\"constant\",\"\(constant.rawValue)\"]"
        case .operation(let head, let children): Self.write(head.rawValue, children, into: &text)
        case .function(let name, let arguments): Self.write(name.text, arguments, into: &text)
        case .matrix(let rows):
            text += "[\"matrix\""
            for row in rows {
                text += ",["
                for (index, entry) in row.enumerated() {
                    if index > 0 { text += "," }
                    entry.write(into: &text)
                }
                text += "]"
            }
            text += "]"
        }
    }

    private static func write(_ head: String, _ children: [Structure], into text: inout String) {
        text += "[\"\(head)\""
        for child in children {
            text += ","
            child.write(into: &text)
        }
        text += "]"
    }

    /// How many nodes it has, each cell of a matrix one of them.
    public var nodeCount: Int {
        var pending = [self]
        var count = 0
        while let structure = pending.popLast() {
            count += 1
            switch structure {
            case .whole, .decimal, .name, .constant: break
            case .operation(_, let children), .function(_, let children): pending += children
            case .matrix(let rows): pending += rows.joined()
            }
        }
        return count
    }

    /// Refuses a structure deeper or longer than the bounds, walking it with
    /// a list of its own.
    func checkBounds() throws(StructureCodingError) {
        var pending: [(Structure, Int)] = [(self, 1)]
        var count = 0
        while let (structure, depth) = pending.popLast() {
            count += 1
            guard count <= Self.maximumNodes else { throw .tooManyNodes }
            guard depth <= Self.maximumDepth else { throw .tooDeep }
            switch structure {
            case .whole, .decimal, .name, .constant: break
            case .operation(_, let children), .function(_, let children): pending += children.map { ($0, depth + 1) }
            case .matrix(let rows): pending += rows.flatMap { $0 }.map { ($0, depth + 2) }
            }
        }
    }
}

/// Why an encoded structure was refused, or a structure could not be
/// encoded.
public enum StructureCodingError: Error, Hashable, Sendable {
    case tooManyBytes(Int)
    /// The structure was written in a version this reader does not read.
    case unsupportedVersion(Int)
    case tooDeep
    case tooManyNodes
    /// The bytes are not the JSON this form uses, at this byte offset.
    case unreadable(Int)
    /// A head this form does not have, with the wrong number of children.
    case wrongCount(String)
    case invalidName(String)
    case unknownConstant(String)
    /// A decimal's scale is below zero, or a matrix has no rows or rows of
    /// different lengths.
    case malformed(String)
    /// The bytes read as a structure but are not the one spelling of it.
    case notCanonical
}
