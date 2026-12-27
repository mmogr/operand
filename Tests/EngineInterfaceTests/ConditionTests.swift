import EngineInterface
import ExpressionCore
import TestSupport
import Testing

/// Where a result holds: what is a condition, in what order its names come, and
/// that a reply with what is none is refused by name. What each shape is written
/// as is `EncodingFixtureTests`'.
struct ConditionTests {
    private typealias Condition = EngineResult.Condition

    private static func structure(_ text: String) throws -> Structure {
        try Structure.decodeExpression(in: Array(text.utf8), at: 0).structure
    }

    private static func condition(_ text: String) throws(EngineCodingError) -> Condition {
        try Condition.decode(in: Array(text.utf8), at: 0).condition
    }

    private func refusal(_ text: String) -> EngineCodingError? {
        do {
            _ = try Self.condition(text)
            return nil
        } catch {
            return error
        }
    }

    @Test func aStatementHasItsSidesInTheOrderTheyAreWrittenWithARelationBetweenEachTwo() throws {
        let condition = try Self.condition(#"[["le",["lt",0,"a"],["div",1,"b"]],["ne","b",0],["ge","c","a"]]"#)
        guard case .statements(let statements) = condition.content else {
            Issue.record("it has no statements")
            return
        }
        #expect(
            statements.map(\.sides) == [
                [try Self.structure("0"), try Self.structure(#""a""#), try Self.structure(#"["div",1,"b"]"#)],
                [try Self.structure(#""b""#), try Self.structure("0")],
                [try Self.structure(#""c""#), try Self.structure(#""a""#)],
            ])
        #expect(statements.map { $0.relations.map(\.sign) } == [["<", "≤"], ["≠"], ["≥"]])
        #expect(condition.names.map(\.text) == ["a", "b", "c"])
        #expect(try Self.condition(#"["r","A","P"]"#).names.map(\.text) == ["r", "A", "P"])
    }

    @Test func whatIsNoConditionIsRefusedByWhatIsWrongWithIt() {
        for (name, text) in ConditionCases.refused {
            #expect(refusal(text) == (text == "[]" ? .structure(.unreadable(1)) : .conditionDoesNotFit), "\(name)")
        }
        #expect(refusal(#"[["ge","a", 0]]"#) == .structure(.unreadable(11)))
        #expect(refusal(#"[["ne","a",007]]"#) == .structure(.notCanonical))
        #expect(refusal(#"[["ne","a"]]"#) == .unreadable(10))
        #expect(refusal(#"[["ne","a",0,1]]"#) == .unreadable(12))
        #expect(refusal(#"[["ge","a"]]"#) == .structure(.wrongCount("ge")))
        #expect(refusal(#"["x1"]"#) == .structure(.invalidName("x1")))
        #expect(refusal(#"["a""#) == .unreadable(4) && refusal("") == .unreadable(0))
    }

    /// A reply says it last, after what is said beside the result.
    @Test func aReplySaysWhereItsResultHoldsLastAndOnlyOnce() throws {
        let head = #"{"version":5,"forms":[{"expression":"b","approximate":false}],"checked":"symbolically""#
        let (remarks, only) = (#","remarks":["real-solutions-only"]"#, #","only-where":[["ge","b",0]]"#)
        let result = EngineResult(
            .init(try Self.structure(#""b""#)), check: .symbolic, remark: [.realSolutionsOnly],
            onlyWhere: try Self.condition(#"[["ge","b",0]]"#))
        #expect(try EngineReply.result(result).encoded() == Array((head + remarks + only + "}").utf8))
        #expect(try EngineReply(encoded: Array((head + remarks + only + "}").utf8)) == .result(result))
        for text in [head + only + remarks + "}", head + only + only + "}", head + #","only-where":[]}"#] {
            #expect(throws: EngineCodingError.self, "\(text)") { try EngineReply(encoded: Array(text.utf8)) }
        }
    }

    /// Each side is held to a structure's bounds as it is written, and a chain or
    /// an inequality to those of the whole.
    @Test func aSidePastTheBoundsOfAStructureIsNotWritten() throws {
        var deep = try Self.structure(#""a""#)
        for _ in 1..<Structure.maximumDepth { deep = .operation(.abs, [deep]) }
        let zero = try Self.structure("0")
        let within = try #require(Condition.Statement(deep, isNot: zero).flatMap { Condition(statements: [$0]) })
        let bytes = try within.encoded()
        #expect(try Condition.decode(in: bytes, at: 0) == (within, bytes.count))
        let past = try #require(
            Condition.Statement(.operation(.greater, [deep, zero])).flatMap { Condition(statements: [$0]) })
        #expect(throws: StructureCodingError.tooDeep) { try past.encoded() }
        let reply = EngineReply.result(EngineResult(.init(zero), check: .symbolic, onlyWhere: past))
        #expect(throws: EngineCodingError.structure(.tooDeep)) { try reply.encoded() }
    }
}
