import ExpressionCore

/// Reads the JSON of a request or a reply in the one spelling the encoded
/// form writes: keys in their order, no white space, strings with no
/// escape. A structure in it is read by `Structure.decodeExpression`.
struct EnvelopeReader {
    private let bytes: [UInt8]
    private(set) var position = 0

    init(_ bytes: [UInt8]) throws(EngineCodingError) {
        guard bytes.count <= EngineCoding.maximumEncodedBytes else { throw .tooManyBytes(bytes.count) }
        self.bytes = bytes
    }

    /// Reads on from `position` in bytes whose count is the caller's to hold.
    init(_ bytes: [UInt8], at position: Int) {
        (self.bytes, self.position) = (bytes, position)
    }

    /// The opening `{"version":` and the version, refused unless it is the
    /// one this code reads.
    mutating func version() throws(EngineCodingError) {
        try expect(#"{"version":"#)
        let version = try whole()
        guard version == EngineCoding.version else { throw .unsupportedVersion(version) }
    }

    /// A whole number of at most nine digits, not negative.
    mutating func whole() throws(EngineCodingError) -> Int {
        let start = position
        var number = 0
        while position < bytes.count, (UInt8(ascii: "0")...UInt8(ascii: "9")).contains(bytes[position]) {
            number = number * 10 + Int(bytes[position] - UInt8(ascii: "0"))
            position += 1
            // No leading zero, and few enough digits not to overflow.
            guard position - start <= 9, bytes[start] != UInt8(ascii: "0") || position - start == 1 else {
                throw .unreadable(start)
            }
        }
        guard position > start else { throw .unreadable(start) }
        return number
    }

    /// Whether `text` comes next, which it reads if so.
    mutating func take(_ text: String) -> Bool {
        let expected = Array(text.utf8)
        guard bytes[position...].starts(with: expected) else { return false }
        position += expected.count
        return true
    }

    mutating func expect(_ text: String) throws(EngineCodingError) {
        guard take(text) else { throw .unreadable(position) }
    }

    /// A string with no escape, and no control character.
    mutating func string() throws(EngineCodingError) -> String {
        try expect("\"")
        let start = position
        while position < bytes.count, bytes[position] != UInt8(ascii: "\"") {
            guard bytes[position] >= 0x20, bytes[position] != UInt8(ascii: "\\") else { throw .unreadable(position) }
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

    mutating func bool() throws(EngineCodingError) -> Bool {
        if take("true") { return true }
        try expect("false")
        return false
    }

    /// A number, as a finite double.
    mutating func double() throws(EngineCodingError) -> Double {
        let start = position
        while position < bytes.count, Self.numeric.contains(bytes[position]) { position += 1 }
        let text = String(bytes[start..<position].map { Character(Unicode.Scalar($0)) })
        guard let value = Double(text), value.isFinite else {
            throw .unreadable(start)
        }
        return value
    }

    /// The forms of a result, from `"forms":` on.
    mutating func forms(ofAnAnswer: Bool) throws(EngineCodingError) -> [EngineResult.Form] {
        try expect(#""forms":"#)
        return try list(allowsNone: false) { reader throws(EngineCodingError) in
            try reader.expect(#"{"expression":"#)
            let expression = try reader.structure(ofAnAnswer: ofAnAnswer)
            try reader.expect(#","approximate":"#)
            let approximate = try reader.bool()
            try reader.expect("}")
            return EngineResult.Form(expression, isApproximate: approximate)
        }
    }

    /// How a result was checked.
    mutating func check() throws(EngineCodingError) -> EngineResult.Check {
        let start = position
        guard let check = EngineResult.Check(rawValue: try string()) else { throw .unreadable(start) }
        return check
    }

    private static let numeric = Set("0123456789+-.e".utf8)

    mutating func structure(ofAnAnswer: Bool = false) throws(EngineCodingError) -> Structure {
        do {
            let (structure, end) = try Structure.decodeExpression(in: bytes, at: position, ofAnAnswer: ofAnAnswer)
            position = end
            return structure
        } catch {
            throw .structure(error)
        }
    }

    /// Where a result holds.
    mutating func condition() throws(EngineCodingError) -> EngineResult.Condition {
        let (condition, end) = try EngineResult.Condition.decode(in: bytes, at: position)
        position = end
        return condition
    }

    /// Reads one item of a list.
    typealias ItemReader<Item> = (inout Self) throws(EngineCodingError) -> Item

    /// A list of one or more items, each read by `item`, or none if
    /// `allowsNone`.
    mutating func list<Item>(allowsNone: Bool, _ item: ItemReader<Item>) throws(EngineCodingError) -> [Item] {
        try expect("[")
        var items: [Item] = []
        if allowsNone, take("]") { return items }
        repeat { items.append(try item(&self)) } while take(",")
        try expect("]")
        return items
    }

    /// The closing `}`, with nothing after it.
    mutating func end() throws(EngineCodingError) {
        try expect("}")
        guard position == bytes.count else { throw .unreadable(position) }
    }
}
