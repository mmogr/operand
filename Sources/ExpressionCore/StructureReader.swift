/// Reads the JSON the encoded form uses, and no more: lists, whole numbers
/// and strings with no escape. It counts what it reads and stops at a bound
/// before reading on, so nothing it is given is built past the bounds.
struct StructureReader {
    private let bytes: [UInt8]
    private(set) var position: Int
    private var count = 0
    /// Whether what is read is an answer, which alone has the heads in
    /// `Head.ofAnswers`.
    private let isOfAnAnswer: Bool

    init(bytes: [UInt8], position: Int = 0, isOfAnAnswer: Bool = false) {
        self.bytes = bytes
        self.position = position
        self.isOfAnAnswer = isOfAnAnswer
    }

    /// The version, read from the start of the encoded form up to the
    /// expression.
    mutating func version() throws(StructureCodingError) -> Int {
        for character in #"{"version":"# { try expect(character) }
        let number = try number()
        for character in #","expression":"# { try expect(character) }
        guard !number.isNegative, number.digits.count <= 9, let version = Int(number.digits) else {
            throw .unreadable(position)
        }
        return version
    }

    /// The end of the encoded form, after the expression.
    mutating func end() throws(StructureCodingError) {
        guard peek == UInt8(ascii: "}"), position + 1 == bytes.count else { throw .notCanonical }
        position += 1
    }

    mutating func structure(depth: Int) throws(StructureCodingError) -> Structure {
        guard depth <= Structure.maximumDepth else { throw .tooDeep }
        count += 1
        guard count <= Structure.maximumNodes else { throw .tooManyNodes }
        switch peek ?? 0 {
        case UInt8(ascii: "\""):
            let text = try string()
            guard let name = Name(text) else { throw .invalidName(text) }
            return .name(name)
        case UInt8(ascii: "-"), UInt8(ascii: "0")...UInt8(ascii: "9"): return .whole(try number())
        case UInt8(ascii: "["): return try list(depth: depth)
        default: throw .unreadable(position)
        }
    }

    private var peek: UInt8? { position < bytes.count ? bytes[position] : nil }

    private mutating func expect(_ character: Character) throws(StructureCodingError) {
        guard peek == character.asciiValue else { throw .unreadable(position) }
        position += 1
    }

    private mutating func number() throws(StructureCodingError) -> WholeNumber {
        let negative = peek == UInt8(ascii: "-")
        if negative { position += 1 }
        let start = position
        while let byte = peek, (UInt8(ascii: "0")...UInt8(ascii: "9")).contains(byte) { position += 1 }
        let digits = String(String.UnicodeScalarView(bytes[start..<position].map { Unicode.Scalar($0) }))
        guard let number = WholeNumber(digits: digits, isNegative: negative) else { throw .unreadable(start) }
        return number
    }

    private mutating func string() throws(StructureCodingError) -> String {
        try expect("\"")
        let start = position
        while let byte = peek, byte != UInt8(ascii: "\"") {
            guard byte >= 0x20, byte != UInt8(ascii: "\\") else { throw .unreadable(position) }
            position += 1
        }
        var scalars = String.UnicodeScalarView()
        var iterator = bytes[start..<position].makeIterator()
        var codec = UTF8()
        decoding: while true {
            switch codec.decode(&iterator) {
            case .scalarValue(let scalar): scalars.append(scalar)
            case .emptyInput: break decoding
            case .error: throw .unreadable(start)
            }
        }
        try expect("\"")
        return String(scalars)
    }

    private mutating func list(depth: Int) throws(StructureCodingError) -> Structure {
        try expect("[")
        let head = try string()
        switch head {
        case "constant":
            try expect(",")
            let text = try string()
            try expect("]")
            guard let constant = Constant(rawValue: text) else { throw .unknownConstant(text) }
            return .constant(constant)
        case "decimal":
            try expect(",")
            let unscaled = try number()
            try expect(",")
            let scale = try number()
            try expect("]")
            guard !scale.isNegative, scale.digits.count <= 5, let places = Int(scale.digits) else {
                throw .malformed("decimal")
            }
            return .decimal(unscaled, scale: places)
        case "matrix": return try matrix(depth: depth)
        default: return try application(of: head, depth: depth)
        }
    }

    /// An operation, or a function applied to its arguments.
    private mutating func application(of head: String, depth: Int) throws(StructureCodingError) -> Structure {
        var children: [Structure] = []
        while peek == UInt8(ascii: ",") {
            position += 1
            children.append(try structure(depth: depth + 1))
        }
        try expect("]")
        if isOfAnAnswer, let operation = Structure.ofAnAnswer(head, children) { return operation }
        if let operation = Head(rawValue: head), !Head.ofAnswers.contains(operation) {
            guard operation.takes(children.count) else { throw .wrongCount(head) }
            return .operation(operation, children)
        }
        guard let name = Name(head) else { throw .invalidName(head) }
        guard !children.isEmpty else { throw .wrongCount(head) }
        return .function(name, children)
    }

    private mutating func matrix(depth: Int) throws(StructureCodingError) -> Structure {
        var rows: [[Structure]] = []
        while peek == UInt8(ascii: ",") {
            position += 1
            try expect("[")
            var row = [try structure(depth: depth + 2)]
            while peek == UInt8(ascii: ",") {
                position += 1
                row.append(try structure(depth: depth + 2))
            }
            try expect("]")
            rows.append(row)
        }
        try expect("]")
        guard let width = rows.first?.count, rows.allSatisfy({ $0.count == width }) else { throw .malformed("matrix") }
        return .matrix(rows)
    }
}

extension Structure {
    /// What stands in an answer alone, by its head and by what a function of that name
    /// could not have for the one meant: a number after `free`, and nothing but
    /// statements after what `where` has first. `nil` for anything else. No name is
    /// spelt as `whole-number`.
    fileprivate static func ofAnAnswer(_ head: String, _ children: [Structure]) -> Structure? {
        switch (Head(rawValue: head), children.first) {
        case (.free, .whole), (.anyWhole, .some):
            return children.count == 1 ? Head(rawValue: head).map { .operation($0, children) } : nil
        case (.holding, .some(let held)):
            let statements = children.dropFirst().compactMap(\.asAStatement)
            return children.count > 1 && statements.count == children.count - 1
                ? .operation(.holding, [held] + statements) : nil
        default: return nil
        }
    }

    /// Itself as a statement of an answer: a relation, or `["ne",A,B]`, which is a
    /// function by that name anywhere but where a statement stands. `nil` for what is
    /// no relation.
    public var asAStatement: Structure? {
        switch self {
        case .operation(.notEqual, _), .operation(.equation, _): return self
        case .operation(let head, _): return head.comparison == nil ? nil : self
        case .function(let name, let sides) where name.text == Head.notEqual.rawValue && sides.count == 2:
            return .operation(.notEqual, sides)
        default: return nil
        }
    }
}
