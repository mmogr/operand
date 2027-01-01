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
        let condition = try Self.condition(
            #"[["eq","d",2],["le",["lt",0,"a"],["div",1,"b"]],["ge","c","a"],["ne","b",0],["some","a","e"]]"#)
        let statements = condition.statements
        #expect(
            statements.map(\.sides) == [
                [try Self.structure(#""d""#), try Self.structure("2")],
                [try Self.structure("0"), try Self.structure(#""a""#), try Self.structure(#"["div",1,"b"]"#)],
                [try Self.structure(#""c""#), try Self.structure(#""a""#)],
                [try Self.structure(#""b""#), try Self.structure("0")],
            ])
        #expect(statements.map { $0.relations.map(\.sign) } == [["="], ["<", "≤"], ["≥"], ["≠"]])
        #expect(condition.some.map(\.text) == ["a", "e"])
        #expect(condition.names.map(\.text) == ["d", "a", "b", "c", "e"])
        #expect(try Self.condition(#"[["some","A","P","r"]]"#).names.map(\.text) == ["A", "P", "r"])
    }

    @Test func whatIsNoConditionIsRefusedByWhatIsWrongWithIt() {
        let odd = ["[]": EngineCodingError.structure(.unreadable(1)), #"[["some"]]"#: .structure(.wrongCount("some"))]
        for (name, text) in ConditionCases.refusedInACase {
            #expect(refusal(text) != nil && (odd[text] == nil || refusal(text) == odd[text]), "\(name)")
        }
        #expect(refusal(#"[["ge","a", 0]]"#) == .structure(.unreadable(11)))
        #expect(refusal(#"[["ne","a",007]]"#) == .structure(.notCanonical))
        #expect(refusal(#"[["ne","a"]]"#) == .conditionDoesNotFit)
        #expect(refusal(#"[["ne","a",0,1]]"#) == .conditionDoesNotFit)
        #expect(refusal(#"[["ge","a"]]"#) == .structure(.wrongCount("ge")))
        #expect(refusal(#"["x1"]"#) == .structure(.invalidName("x1")))
        #expect(refusal(#"[["ne","a",0]"#) == .unreadable(13) && refusal("") == .unreadable(0))
    }

    /// What a worksheet saved before version 10 says of it is three statements at most,
    /// or names, and is read and written in that spelling as it was.
    @Test func aConditionIsReadAndWrittenInTheSpellingBeforeCasesToo() throws {
        for (name, text) in ConditionCases.held {
            let (condition, end) = try Condition.decode(in: Array(text.utf8), at: 0, .before)
            #expect(end == text.utf8.count, "\(name)")
            #expect(try condition.encoded(.before) == Array(text.utf8), "\(name)")
        }
        for (name, text) in ConditionCases.refused {
            #expect(throws: EngineCodingError.self, "\(name)") {
                try Condition.decode(in: Array(text.utf8), at: 0, .before)
            }
        }
    }

    /// An answer saved before version 10 says it in any order. It is read as what a case
    /// says, and is written in that order again.
    @Test func whatWasSavedInAnotherOrderIsReadAsWhatACaseSays() throws {
        for (saved, expected) in ConditionCases.inAnotherOrder {
            let (condition, end) = try Condition.decode(in: Array(saved.utf8), at: 0, .before)
            let inACase = try Self.condition(expected)
            #expect(end == saved.utf8.count && condition == inACase, "\(saved)")
            #expect(try condition.encoded() == Array(expected.utf8), "\(saved)")
            if saved.contains("[[") { #expect(refusal(saved) == .conditionDoesNotFit, "\(saved)") }
        }
    }

    /// A case says it first, and once.
    @Test func aCaseSaysWhereItHoldsFirstAndOnlyOnce() throws {
        let (head, others) = (#"{"version":6,"cases":[{"#, #"}],"others":"not-given"}"#)
        let form =
            #""checked":"symbolically","forms":[{"expression":"b","approximate":false}],"#
            + #""remarks":["real-solutions-only"]"#
        let only = #""where":[["ge","b",0]]"#
        let result = EngineResult(
            .init(try Self.structure(#""b""#)), check: .symbolic, remark: [.realSolutionsOnly],
            onlyWhere: try Self.condition(#"[["ge","b",0]]"#))
        let written = Array("\(head)\(only),\(form)\(others)".utf8)
        #expect(try EngineReply.result(result).encoded() == written)
        #expect(try EngineReply(encoded: written) == .result(result))
        for text in [
            "\(head)\(form),\(only)\(others)", "\(head)\(only),\(only),\(form)\(others)",
            #"\#(head)"where":[],\#(form)\#(others)"#,
        ] {
            #expect(throws: EngineCodingError.self, "\(text)") { try EngineReply(encoded: Array(text.utf8)) }
        }
    }

    /// Each side is held to a structure's bounds as it is written, and a chain or
    /// an inequality to those of the whole.
    @Test func aSidePastTheBoundsOfAStructureIsNotWritten() throws {
        var deep = try Self.structure(#""a""#)
        for _ in 1..<Structure.maximumDepth { deep = .operation(.abs, [deep]) }
        let zero = try Self.structure("0")
        guard case .operation(_, let inside) = deep else { return }
        let within = try #require(
            Condition.Statement(.operation(.notEqual, [inside[0], zero])).flatMap { Condition(statements: [$0]) })
        let bytes = try within.encoded()
        #expect(try Condition.decode(in: bytes, at: 0) == (within, bytes.count))
        let past = try #require(
            Condition.Statement(.operation(.greater, [deep, zero])).flatMap { Condition(statements: [$0]) })
        #expect(throws: StructureCodingError.tooDeep) { try past.encoded() }
        let reply = EngineReply.result(EngineResult(.init(zero), check: .symbolic, onlyWhere: past))
        #expect(throws: EngineCodingError.structure(.tooDeep)) { try reply.encoded() }
    }
}
