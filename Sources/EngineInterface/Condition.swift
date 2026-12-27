import ExpressionCore

extension EngineResult {
    /// Where a result with other names in it holds: at the values of the names at
    /// which every statement of it is true. Where those are too long to read it is
    /// the names it turns on, and says only that there are values at which the
    /// result does not hold. A result with none holds wherever it has a value.
    ///
    /// It is maths and not a kind of `Remark`, and stands beside the set of those.
    /// In a reply and in a saved worksheet it is written in one way (`E` is a
    /// structure as `StructureCoding.swift` writes the expression inside its version):
    ///
    ///     [["gt",E,E],["ne",E,E],["le",["lt",E,E],E]]
    ///     ["a","b"]
    ///
    /// A statement is an inequality; or `ne` and two sides that are not equal,
    /// which is no head of a structure; or a chain, written from its least side up
    /// as an inequality with another on its left, so the last above is E < E ≤ E.
    public struct Condition: Hashable, Sendable {
        public let content: Content

        /// The most statements there are.
        public static let maximumStatements = 3

        /// `nil` for no statement, more than `maximumStatements`, or one twice.
        public init?(statements: [Statement]) {
            guard (1...Self.maximumStatements).contains(statements.count), Set(statements).count == statements.count
            else { return nil }
            content = .statements(statements)
        }

        /// `nil` for no name, or one twice.
        public init?(names: [Name]) {
            guard !names.isEmpty, Set(names).count == names.count else { return nil }
            content = .names(names)
        }

        /// The names it is of, each once: those given, or those in its statements in
        /// the order they come in.
        public var names: [Name] {
            guard case .statements(let statements) = content else { return namesGiven }
            var seen: Set<Name> = []
            return statements.flatMap(\.sides).flatMap(\.namesInOrder).filter { seen.insert($0).inserted }
        }

        private var namesGiven: [Name] { if case .names(let names) = content { names } else { [] } }
    }
}

extension EngineResult.Condition {
    public enum Content: Hashable, Sendable {
        /// One or more, all of which are to be true.
        case statements([Statement])
        /// One or more, in the order they are said in.
        case names([Name])
    }

    /// Two sides and what holds between them, or three, from the least up, and
    /// what holds between each and the next. A name is in one at least. No side
    /// has a relation, a definition, a list, a tuple, a matrix, the constant for
    /// any whole number or a function named `ne` in it.
    public struct Statement: Hashable, Sendable {
        public let sides: [Structure]
        /// One fewer than the sides.
        public let relations: [Relation]

        /// The statement an inequality says, or a chain of two, or `nil` for any
        /// other structure.
        public init?(_ inequality: Structure) {
            guard case .operation(let head, let sides) = inequality, let last = head.comparison, sides.count == 2 else {
                return nil
            }
            if case .operation(let inner, let least) = sides[0], let first = inner.comparison, least.count == 2 {
                guard [first, last].allSatisfy({ $0 == .less || $0 == .lessOrEqual }) else { return nil }
                self.init(sides: least + [sides[1]], relations: [.comparison(first), .comparison(last)])
            } else {
                self.init(sides: sides, relations: [.comparison(last)])
            }
        }

        /// The statement that two structures are not equal.
        public init?(_ left: Structure, isNot right: Structure) {
            self.init(sides: [left, right], relations: [.notEqual])
        }

        private init?(sides: [Structure], relations: [Relation]) {
            guard sides.allSatisfy(\.isASide), sides.contains(where: { !$0.namesInOrder.isEmpty }) else { return nil }
            self.sides = sides
            self.relations = relations
        }

        /// The statement in its encoded form.
        fileprivate func encoded() throws(StructureCodingError) -> [UInt8] {
            var whole = sides[0]
            for (relation, side) in zip(relations, sides.dropFirst()) {
                guard case .comparison(let comparison) = relation else {
                    return Array(#"["ne","#.utf8) + (try whole.encodedExpression()) + Array(",".utf8)
                        + (try side.encodedExpression()) + Array("]".utf8)
                }
                whole = .operation(comparison.head, [whole, side])
            }
            return try whole.encodedExpression()
        }
    }
}

extension EngineResult.Condition {
    /// The condition in its encoded form, or why it has none: a side past a
    /// structure's bounds.
    public func encoded() throws(StructureCodingError) -> [UInt8] {
        let parts: [[UInt8]]
        switch content {
        case .statements(let statements):
            parts = try statements.map { statement throws(StructureCodingError) in try statement.encoded() }
        case .names(let names): parts = names.map { Array("\"\($0.text)\"".utf8) }
        }
        return Array("[".utf8) + Array(parts.joined(separator: ",".utf8)) + Array("]".utf8)
    }

    /// The condition whose encoded form starts at `start` in `bytes`, and the
    /// offset just after it. It is refused unless it is what `encoded()` writes,
    /// and past `maximumStatements` before another is read. The bytes around it
    /// are the caller's.
    public static func decode(
        in bytes: [UInt8], at start: Int
    ) throws(EngineCodingError) -> (condition: Self, end: Int) {
        var reader = ConditionReader(bytes: bytes, position: start)
        let condition = try reader.condition()
        return (condition, reader.position)
    }
}

private struct ConditionReader {
    let bytes: [UInt8]
    var position: Int

    mutating func condition() throws(EngineCodingError) -> EngineResult.Condition {
        try expect("[")
        var statements: [EngineResult.Condition.Statement] = []
        var names: [Name] = []
        repeat {
            if take(#"["ne","#) {
                let left = try structure()
                try expect(",")
                let right = try structure()
                try expect("]")
                guard let statement = EngineResult.Condition.Statement(left, isNot: right) else {
                    throw .conditionDoesNotFit
                }
                statements.append(statement)
            } else {
                let read = try structure()
                if case .name(let name) = read {
                    names.append(name)
                } else if let statement = EngineResult.Condition.Statement(read) {
                    statements.append(statement)
                } else {
                    throw .conditionDoesNotFit
                }
            }
            guard statements.count <= EngineResult.Condition.maximumStatements, statements.isEmpty || names.isEmpty
            else { throw .conditionDoesNotFit }
        } while take(",")
        try expect("]")
        let read = names.isEmpty ? EngineResult.Condition(statements: statements) : EngineResult.Condition(names: names)
        guard let read else { throw .conditionDoesNotFit }
        return read
    }

    private mutating func structure() throws(EngineCodingError) -> Structure {
        do {
            let (structure, end) = try Structure.decodeExpression(in: bytes, at: position)
            position = end
            return structure
        } catch {
            throw .structure(error)
        }
    }

    private mutating func take(_ text: String) -> Bool {
        guard position <= bytes.count, bytes[position...].starts(with: text.utf8) else { return false }
        position += text.utf8.count
        return true
    }

    private mutating func expect(_ text: String) throws(EngineCodingError) {
        guard take(text) else { throw .unreadable(position) }
    }
}

extension Structure {
    /// The structures in it, itself first, each before those it holds and in the
    /// order they are written, walked with a list of its own.
    private var parts: [Structure] {
        var (parts, pending) = ([Structure](), [self])
        while let part = pending.popLast() {
            parts.append(part)
            switch part {
            case .whole, .decimal, .name, .constant: break
            case .operation(_, let children), .function(_, let children): pending += children.reversed()
            case .matrix(let rows): pending += rows.joined().reversed()
            }
        }
        return parts
    }

    fileprivate var namesInOrder: [Name] {
        parts.compactMap { if case .name(let name) = $0 { name } else { nil } }
    }

    /// Whether it may be a side of a statement.
    fileprivate var isASide: Bool {
        parts.allSatisfy { part in
            switch part {
            case .matrix, .constant(.wholeNumber): false
            case .operation(let head, _): head.comparison == nil && ![.equation, .define, .list, .tuple].contains(head)
            // A statement that two sides are not equal, where none may be.
            case .function(let name, _): name.text != "ne"
            case .whole, .decimal, .name, .constant: true
            }
        }
    }
}
