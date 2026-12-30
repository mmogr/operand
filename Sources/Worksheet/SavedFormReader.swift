import EngineInterface
import ExpressionCore
import Operations

extension Worksheet {
    /// The worksheet `bytes` save, in the form `SavedForm` documents, with
    /// every line worked out again; or the refusal that says why there is
    /// none. The bytes are only read.
    public init(saved bytes: [UInt8]) throws(SavedFormRefusal) {
        var reader = SavedFormReader(bytes)
        self = try reader.worksheet().worked()
    }

    fileprivate init(sections: [Section], nextIdentity: Int) {
        self.sections = sections
        self.nextIdentity = nextIdentity
    }
}

/// Reads the saved form in its one spelling, holding each count and
/// identity to the worksheet's bounds as it goes.
private struct SavedFormReader {
    private let bytes: [UInt8]
    private var position = 0
    private var next = 0
    private var identities: Set<Int> = []
    private var lineCount = 0
    /// The version the bytes are in.
    private var version = SavedForm.version

    init(_ bytes: [UInt8]) {
        self.bytes = bytes
    }

    mutating func worksheet() throws(SavedFormRefusal) -> Worksheet {
        guard bytes.count <= SavedForm.maximumEncodedBytes else { throw .tooManyBytes(bytes.count) }
        try readVersion()
        try expect(#","next":"#)
        next = try number(in: 1...(Worksheet.maximumIdentity + 1))
        try expect(#","sections":["#)
        var sections: [Section] = []
        repeat {
            guard sections.count < Worksheet.maximumSections else { throw .unreadable(position) }
            sections.append(try section())
        } while take(",")
        try expect("]}")
        guard position == bytes.count else { throw .unreadable(position) }
        return Worksheet(sections: sections, nextIdentity: next)
    }

    /// The opening `{"version":` and the version: a later one is refused as
    /// newer, and one below 1 as unreadable.
    private mutating func readVersion() throws(SavedFormRefusal) {
        try expect(#"{"version":"#)
        let start = position
        let version = try number(in: 0...999_999_999)
        guard version <= SavedForm.version else { throw .newerVersion(version) }
        guard version >= 1 else { throw .unreadable(start) }
        self.version = version
    }

    private mutating func section() throws(SavedFormRefusal) -> Section {
        try expect(#"{"id":"#)
        let id = try identity()
        try expect(#","title":"#)
        let title = try title()
        try expect(#","lines":["#)
        var lines: [Line] = []
        if !take("]") {
            repeat { lines.append(try line()) } while take(",")
            try expect("]")
        }
        try expect("}")
        return Section(id: SectionID(id), title: title, lines: lines)
    }

    private mutating func line() throws(SavedFormRefusal) -> Line {
        guard lineCount < Worksheet.maximumLines else { throw .unreadable(position) }
        lineCount += 1
        try expect(#"{"id":"#)
        let id = try identity()
        try expect(#","tree":"#)
        let start = position
        let end = try span()
        let tree: ExpressionTree
        do {
            tree = try ExpressionTree(encoded: Array(bytes[start..<end]))
        } catch {
            throw .tree(error, offset: start)
        }
        guard version >= 6 || !tree.holdsAComparison, version >= 9 || !tree.holdsASystem else {
            throw .unreadable(start)
        }
        position = end
        let plot = version >= 3 && take(#","plot":"#) ? self.plot() : nil
        let range = version >= 4 && take(#","range":"#) ? self.range() : nil
        let point = version >= 5 && take(#","point":["#) ? try self.point() : nil
        let origin = take(#","origin":"#) ? try self.origin() : nil
        var line = Line(id: LineID(id), expression: tree, origin: origin)
        line.plot = plot
        line.range = range
        line.point = point
        if take(#","answer":"#) {
            let start = position
            position = try span()
            var answer = AnswerReader(bytes: bytes, position: start, end: position, version: version)
            if let kept = answer.answer(), !Self.isNative(kept.asked, origin) {
                let request = EngineRequest(
                    operation: origin?.operation ?? .simplify, expression: kept.asked,
                    arguments: origin?.arguments ?? [])
                line.saved = .answered(kept.answer, for: request)
            }
        }
        try expect("}")
        return line
    }

    /// The number of a line's curve, or `nil` for a value that is not one a
    /// worksheet gives, which loses the curve and not the line.
    private mutating func plot() -> Int? {
        guard let number = value().flatMap({ Int($0) }) else { return nil }
        return (0..<Worksheet.maximumLines).contains(number) ? number : nil
    }

    /// The range of a line's slider, or `nil` for a value that is not one,
    /// which loses the range and not the line.
    private mutating func range() -> SliderRange? {
        guard let ends = value()?.wholeMatch(of: /"(-?[0-9.]+):(-?[0-9.]+)"/)?.output else { return nil }
        return try? SliderRange(from: String(ends.1), to: String(ends.2))
    }

    /// What the graph gave for a line that holds a point of it. A value that
    /// is not that refuses the file, as without it a rounded coordinate would
    /// be read as exact.
    private mutating func point() throws(SavedFormRefusal) -> PointMark {
        let across = try coordinate()
        try expect(",")
        let height = try coordinate()
        try expect("]")
        return PointMark(across: across, height: height)
    }

    private mutating func coordinate() throws(SavedFormRefusal) -> PointMark.Coordinate {
        try expect(#"{"value":"#)
        let value = try structure()
        try expect(#","rounded":"#)
        let isRounded = take("true")
        if !isRounded { try expect("false") }
        try expect("}")
        return .init(value, isRounded: isRounded)
    }

    /// What is written up to the next comma or the end of the line.
    private mutating func value() -> String? {
        let start = position
        while position < bytes.count, ![UInt8(ascii: ","), UInt8(ascii: "}")].contains(bytes[position]) {
            position += 1
        }
        return AnswerReader.text(bytes[start..<position])
    }

    /// Whether what a line typed asks is of the native arithmetic's shape,
    /// so no answer of the engine to it is taken back. Nothing is worked
    /// out to find it.
    private static func isNative(_ asked: Structure, _ origin: Origin?) -> Bool {
        origin == nil && asked.isNativeShaped
    }

    private mutating func origin() throws(SavedFormRefusal) -> Origin {
        try expect(#"{"operation":""#)
        let start = position
        // The name is what the quotes hold, whatever its characters, and the
        // table says whether it is an operation's.
        while position < bytes.count, bytes[position] != UInt8(ascii: "\"") { position += 1 }
        guard let name = AnswerReader.text(bytes[start..<position]), let operation = OperationID(rawValue: name) else {
            throw .unreadable(start)
        }
        try expect(#"","arguments":["#)
        // One argument for each of the operation's parameters, and no more
        // are read.
        let count = OperationTable.operations.first { $0.id == operation }?.parameters.count ?? 0
        var arguments: [Structure] = []
        if !take("]") {
            repeat {
                guard arguments.count < count else { throw .unreadable(position) }
                arguments.append(try structure())
            } while take(",")
            try expect("]")
        }
        guard arguments.count == count else { throw .unreadable(position) }
        try expect(#","source":"#)
        let source = try number(in: 1...Worksheet.maximumIdentity)
        guard source < next else { throw .unreadable(position) }
        try expect("}")
        return Origin(operation: operation, arguments: arguments, source: LineID(source))
    }

    private mutating func structure() throws(SavedFormRefusal) -> Structure {
        do {
            let (structure, end) = try Structure.decodeExpression(in: bytes, at: position)
            position = end
            return structure
        } catch {
            throw .unreadable(position)
        }
    }

    /// A title: a string in which only `"` and `\` are escaped, that
    /// `Section.isTitle(_:)` allows.
    private mutating func title() throws(SavedFormRefusal) -> String {
        let start = position
        try expect("\"")
        var scalars: [UInt8] = []
        while position < bytes.count, bytes[position] != UInt8(ascii: "\"") {
            var byte = bytes[position]
            if byte == UInt8(ascii: "\\") {
                position += 1
                guard position < bytes.count, [UInt8(ascii: "\\"), UInt8(ascii: "\"")].contains(bytes[position]) else {
                    throw .unreadable(position)
                }
                byte = bytes[position]
            }
            guard byte >= 0x20, scalars.count < Section.maximumTitleLength * 4 else { throw .unreadable(position) }
            scalars.append(byte)
            position += 1
        }
        try expect("\"")
        guard let title = AnswerReader.text(scalars[...]), Section.isTitle(title) else { throw .unreadable(start) }
        return title
    }

    /// An identity of a line or a section: below `next`, and not given
    /// before in the file.
    private mutating func identity() throws(SavedFormRefusal) -> Int {
        let id = try number(in: 1...Worksheet.maximumIdentity)
        guard id < next, identities.insert(id).inserted else { throw .identities }
        return id
    }

    /// A whole number in decimal with no sign and no leading zero, within
    /// `range`.
    private mutating func number(in range: ClosedRange<Int>) throws(SavedFormRefusal) -> Int {
        let start = position
        var value = 0
        while position < bytes.count, (UInt8(ascii: "0")...UInt8(ascii: "9")).contains(bytes[position]) {
            guard position - start < 10, bytes[start] != UInt8(ascii: "0") || position == start else {
                throw .unreadable(start)
            }
            value = value * 10 + Int(bytes[position] - UInt8(ascii: "0"))
            position += 1
        }
        guard position > start, range.contains(value) else { throw .unreadable(start) }
        return value
    }

    /// The end of the object that starts here, found by counting brackets
    /// outside strings, without reading what it holds.
    private func span() throws(SavedFormRefusal) -> Int {
        guard position < bytes.count, bytes[position] == UInt8(ascii: "{") else { throw .unreadable(position) }
        var depth = 0
        var inString = false
        var index = position
        while index < bytes.count {
            let byte = bytes[index]
            if inString {
                if byte == UInt8(ascii: "\\") { index += 1 } else if byte == UInt8(ascii: "\"") { inString = false }
            } else if byte == UInt8(ascii: "\"") {
                inString = true
            } else if byte == UInt8(ascii: "{") || byte == UInt8(ascii: "[") {
                depth += 1
            } else if byte == UInt8(ascii: "}") || byte == UInt8(ascii: "]") {
                depth -= 1
                if depth == 0 { return index + 1 }
            }
            index += 1
        }
        throw .unreadable(position)
    }

    private mutating func take(_ text: String) -> Bool {
        let expected = Array(text.utf8)
        guard bytes[position...].starts(with: expected) else { return false }
        position += expected.count
        return true
    }

    private mutating func expect(_ text: String) throws(SavedFormRefusal) {
        guard take(text) else { throw .unreadable(position) }
    }
}
