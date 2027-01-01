import ExpressionCore

extension EngineResult {
    /// Where a case of a result holds: at the values of the letters at which every
    /// statement of it is true, and, where it names some letters too, only at some
    /// values of those, which it does not say. It is maths and not a kind of
    /// `Remark`, and stands apart from the set of those.
    ///
    /// In a case it is written so (`E` is a structure as `StructureCoding.swift` writes
    /// the expression inside its version), its statements in one order
    /// (`ConditionOrder.swift`) and the letters it says nothing exact of last:
    ///
    ///     [["eq",E,E],["le",["lt",E,E],E],["ne",E,E],["some","a","b"]]
    ///
    /// A statement is an equation, an inequality, or `ne` and two sides that are not
    /// equal; or a chain (`Chain`), always from its least side up, so the second above
    /// is E < E ≤ E. A saved worksheet before version 10 writes it under
    /// `only-where`, as three statements at most of which none is an equation, or as
    /// the names alone: `["a","b"]`.
    public struct Condition: Hashable, Sendable {
        /// All of which are to be true, in their order.
        public let statements: [Statement]
        /// The letters it holds only for some values of, in the order of their text.
        public let some: [Name]

        /// The most statements there are, here and about the numbers of a solution.
        public static let maximumStatements = 8
        /// The most a saved worksheet before version 10 has.
        static let maximumStatementsBefore = 3

        /// What these say, put in its order and each thing once. `nil` for nothing said,
        /// or more than `maximumStatements`.
        public init?(statements: [Statement] = [], some: [Name] = []) {
            self.statements = Self.inOrder(statements)
            self.some = Set(some).sorted { $0.text.utf8.lexicographicallyPrecedes($1.text.utf8) }
            guard !statements.isEmpty || !some.isEmpty, self.statements.count <= Self.maximumStatements else {
                return nil
            }
        }

        /// The letters it is of, each once: those in its statements in the order they
        /// come in, and then the others it names.
        public var names: [Name] {
            var seen: Set<Name> = []
            return (statements.flatMap(\.sides).flatMap(\.freeNames) + some).filter { seen.insert($0).inserted }
        }

        /// Whether a saved worksheet before version 10 has a way to write it.
        var isSaidBefore: Bool {
            guard !statements.isEmpty else { return true }
            return some.isEmpty && statements.count <= Self.maximumStatementsBefore
                && !statements.contains { $0.relations == [.equal] }
        }
    }
}

extension EngineResult.Condition {
    /// Two sides and what holds between them, or three, from the least up, and
    /// what holds between each and the next. A name is in one at least, and in each
    /// bound of a chain. No side has a relation, a definition, a list, a tuple, a
    /// system, a matrix or a number an answer leaves free in it, or is infinity.
    public struct Statement: Hashable, Sendable {
        public let sides: [Structure]
        /// One fewer than the sides.
        public let relations: [Relation]

        /// The statement a structure says, or `nil` for one that says none.
        public init?(_ structure: Structure) {
            self.init(structure, ofNumbers: false)
            guard bounds.allSatisfy({ $0.sides.contains { !$0.freeNames.isEmpty } }) else { return nil }
        }

        init(sides: [Structure], relations: [Relation]) {
            (self.sides, self.relations) = (sides, relations)
        }

        /// The same of a statement about the free and whole numbers of a solution,
        /// which may have those in its sides, and need have no name.
        init?(_ structure: Structure, ofNumbers: Bool) {
            guard case .operation(let head, let parts) = structure, parts.count == 2 else { return nil }
            if let chain = structure.chain {
                guard chain.signs[0].pointsUp else { return nil }
                (sides, relations) = (chain.sides, chain.signs.map(Relation.comparison))
            } else if let sign = head.comparison {
                (sides, relations) = (parts, [.comparison(sign)])
            } else {
                guard head == .equation || head == .notEqual else { return nil }
                (sides, relations) = (parts, [head == .equation ? .equal : .notEqual])
            }
            // A function named as a statement that two sides are not equal is refused too.
            guard
                sides.allSatisfy({ side in
                    side.isAValue(withNumbers: ofNumbers) && !side.isInfinite
                        && !side.parts.contains {
                            if case .function(let name, _) = $0 { name.text == "ne" } else { false }
                        }
                })
            else { return nil }
        }

        /// The structure that says it.
        public var structure: Structure {
            zip(relations, sides.dropFirst()).reduce(sides[0]) { whole, next in
                switch next.0 {
                case .comparison(let sign): .operation(sign.head, [whole, next.1])
                case .equal: .operation(.equation, [whole, next.1])
                case .notEqual: .operation(.notEqual, [whole, next.1])
                }
            }
        }
    }
}

extension EngineResult.Condition {
    /// The two ways a condition is written, as `Condition` says: in a case, and in a
    /// saved worksheet before version 10.
    public enum Spelling: Sendable { case inACase, before }

    /// The condition in its encoded form, or why it has none: a side past a
    /// structure's bounds.
    public func encoded(_ spelling: Spelling = .inACase) throws(StructureCodingError) -> [UInt8] {
        var parts = try statements.map { statement throws(StructureCodingError) in
            try statement.structure.encodedExpression()
        }
        let names = some.map { Array("\"\($0.text)\"".utf8) }
        if spelling == .before {
            parts += names
        } else if !names.isEmpty {
            parts.append(Array(#"["some","#.utf8) + Array(names.joined(separator: ",".utf8)) + Array("]".utf8))
        }
        return Array("[".utf8) + Array(parts.joined(separator: ",".utf8)) + Array("]".utf8)
    }

    /// The condition whose encoded form starts at `start` in `bytes`, and the
    /// offset just after it. In a case it is refused unless it is what `encoded(_:)`
    /// writes, and one from before is put in that order. Either is refused past the most
    /// statements it may have before another is read. The bytes around it are the caller's.
    public static func decode(
        in bytes: [UInt8], at start: Int, _ spelling: Spelling = .inACase
    ) throws(EngineCodingError) -> (condition: Self, end: Int) {
        var reader = ConditionReader(bytes: bytes, position: start)
        let condition = try reader.condition(spelling)
        return (condition, reader.position)
    }
}

private struct ConditionReader {
    typealias Condition = EngineResult.Condition

    let bytes: [UInt8]
    var position: Int

    mutating func condition(
        _ spelling: Condition.Spelling
    ) throws(EngineCodingError) -> Condition {
        let most = spelling == .before ? Condition.maximumStatementsBefore : Condition.maximumStatements
        try expect("[")
        var statements: [Condition.Statement] = []
        var some: [Name] = []
        repeat {
            guard some.isEmpty || spelling == .before else { throw .conditionDoesNotFit }
            if spelling == .inACase, take(#"["some","#) {
                repeat { some.append(try name()) } while take(",")
                try expect("]")
                continue
            }
            let read = try structure()
            if case .name(let name) = read, spelling == .before {
                some.append(name)
            } else {
                guard let statement = Condition.Statement(read.asAStatement ?? read) else {
                    throw .conditionDoesNotFit
                }
                statements.append(statement)
            }
            guard statements.count <= most else { throw .conditionDoesNotFit }
        } while take(",")
        try expect("]")
        guard let read = Condition(statements: statements, some: some) else { throw .conditionDoesNotFit }
        guard
            spelling == .inACase
                ? read.statements == statements && read.some == some : Self.isOfBefore(statements, some)
        else {
            throw .conditionDoesNotFit
        }
        return read
    }

    /// Whether a worksheet before version 10 may say these: no equation, and no names beside them.
    private static func isOfBefore(_ statements: [Condition.Statement], _ some: [Name]) -> Bool {
        (statements.isEmpty || some.isEmpty) && !statements.contains { $0.relations == [.equal] }
    }

    private mutating func name() throws(EngineCodingError) -> Name {
        guard case .name(let name) = try structure() else { throw .conditionDoesNotFit }
        return name
    }

    private mutating func structure() throws(EngineCodingError) -> Structure {
        do {
            let (structure, end) = try Structure.decodeExpression(in: bytes, at: position, ofAnAnswer: true)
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
