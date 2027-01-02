import EngineInterface
import ExpressionCore
import Operations
import Testing

@testable import Worksheet

/// An equation with an unknown matrix is solved for it, of the size that the others in it
/// have, those on lines above among them.
struct SolvedMatrixTests {
    private static let above = [
        #"["define","A",["matrix",[1,2,3],[4,5,6]]]"#, #"["define","B",["matrix",[1,2],[3,4]]]"#,
    ]
    private static let equation = #"["eq",["mul","A","X"],"B"]"#

    private static func whole(_ line: Line) throws -> SelectionLevel {
        let whole = Selection(slot: .root, range: 0..<line.expression.root.nodes.count)
        return try #require(line.expression.path(from: whole, with: line.names).first)
    }

    private static func typed(_ lines: [String]) async throws -> Worksheet {
        var worksheet = Worksheet()
        for line in lines { worksheet = try await worksheet.typing(line) }
        return worksheet
    }

    @Test func theEngineIsAskedForAMatrixOfTheSizeThatThoseAboveFix() async throws {
        let typed = try await Self.typed(Self.above + [Self.equation])
        let line = try #require(typed.lines.last)
        let level = try Self.whole(line)
        let offer = try #require(line.offers(for: level).first)
        #expect(offer.badge == "Solve for matrix X (3 × 2)")
        let made = try typed.applying(try typed.operating(offer, on: level.selection, in: line.id))
        let solved = try #require(made.lines.last)
        guard case .waiting(let request) = solved.state else {
            Issue.record("It asks the engine nothing: \(solved.state)")
            return
        }
        #expect(request.arguments == [try Typed.structure(#"["matrix-of","X",3,2]"#)])
        #expect(
            request.expression
                == (try Typed.structure(#"["eq",["mul",["matrix",[1,2,3],[4,5,6]],"X"],["matrix",[1,2],[3,4]]]"#)))
        // A number left free in it has a letter, and it is saved with what it was solved for.
        let one = try Typed.structure("1")
        let left = Structure.operation(.free, [one])
        let answer = Structure.operation(
            .equation, [try Typed.structure(#""X""#), .matrix([[left, one], [one, one], [one, one]])])
        let result = EngineResult(EngineResult.Form(answer), check: .symbolic)
        let answered = made.answering(solved.id, request, with: .result(result))
        #expect(answered.lines.last?.state.forms.count == 1)
        let read = await Settling.natively(try Worksheet(saved: try answered.saved()))
        #expect(read == answered && read.lines.last?.origin == solved.origin)
    }

    /// A row of a brace is offered what it would be on a line of its own.
    @Test func aRowOfABraceSeesTheMatricesAbove() async throws {
        let brace = #"["system",\#(Self.equation),["eq",["mul",2,"x"],6]]"#
        let line = try #require(try await Self.typed(Self.above + [brace]).lines.last)
        let alone = try #require(try await Self.typed(Self.above + [Self.equation]).lines.last)
        let offers = try [0, 1].map { try line.offers(for: Self.row($0, of: line)) }
        #expect(offers[0].map(\.badge) == ["Solve for matrix X (3 × 2)"])
        #expect(try offers[0] == alone.offers(for: Self.whole(alone)))
        // A row of numbers is as it was, and so is a part of a row.
        #expect(offers[1].map(\.badge) == ["Solve for x"])
        let numbers = #"["system",["eq",["add","x","y"],"c"],["eq","y",1]]"#
        let system = try #require(try await Self.typed([#"["define","c",3]"#, numbers]).lines.last)
        #expect(try system.offers(for: Self.row(0, of: system)).map(\.badge) == ["Solve for x", "Solve for y"])
        let side = try Self.row(0, of: line, upTo: 2)
        #expect(line.offers(for: side) == OperationTable.offers(for: side, besides: line.valued))
        // It is asked of the engine with the values in it.
        let typed = try await Self.typed(Self.above + [brace])
        let source = try #require(typed.lines.last)
        let level = try Self.row(0, of: source)
        let made = try typed.applying(try typed.operating(offers[0][0], on: level.selection, in: source.id))
        guard case .waiting(let request)? = made.lines.last?.state else {
            Issue.record("It asks the engine nothing")
            return
        }
        #expect(request.arguments == [try Typed.structure(#"["matrix-of","X",3,2]"#)])
    }

    private static func row(_ row: Int, of line: Line, upTo end: Int? = nil) throws -> SelectionLevel {
        let brace = try #require(line.expression.root.system)
        let slot = SlotReference.slot(.row(row), template: brace.node.id)
        let selection = Selection(slot: slot, range: 0..<(end ?? brace.rows.rows[row].nodes.count))
        return try #require(line.expression.path(from: selection, with: line.names).first)
    }

    /// X with a value above is no unknown, and there are no other letters to choose from
    /// where it is a matrix in a system.
    @Test func aMatrixWithAValueAboveIsNotSolvedFor() async throws {
        let typed = try await Self.typed(Self.above + [#"["define","X",2]"#, Self.equation])
        let line = try #require(typed.lines.last)
        #expect(try line.offers(for: Self.whole(line)).allSatisfy { !$0.badge.contains("matrix") })
        let brace =
            #"["system",["eq",["mul",["matrix",[1,2],[3,4]],"X"],["mul","a",["matrix",[1],[2]]]]"#
            + #",["eq",["mul","b","X"],["matrix",[1],[2]]]]"#
        let system = try #require(try await Self.typed([brace]).lines.last)
        let level = try Self.whole(system)
        #expect(system.offers(for: level).map(\.badge) == ["Solve for matrix X (2 × 1)"])
        #expect(LetterChoice(on: level, in: system) == nil)
    }
}
