import EngineInterface
import ExpressionCore
import Operations
import Testing

@testable import Worksheet

/// Substitute puts an expression in place of a name: the line it makes says
/// what in place of what, reads the names the worksheet defines there as in
/// any line, and is saved with it.
struct ReplacementTests {
    /// A worksheet with a line for each of `expressions`, and under the last
    /// one the line Substitute for `name` makes of it with `replacement`.
    private static func substituting(
        _ replacement: String, for name: String, in expressions: [String]
    ) async throws -> Worksheet {
        var worksheet = Worksheet()
        for expression in expressions { worksheet = try await worksheet.typing(expression) }
        let source = try #require(worksheet.lines.last)
        let whole = Selection(slot: .root, range: 0..<source.expression.root.nodes.count)
        let offer = try OperationLineTests.offer("Substitute for \(name)", on: whole, of: source)
        let change = try worksheet.operating(
            offer, replacement: try Typed.structure(replacement), on: whole, in: source.id)
        return try await worksheet.changing(change)
    }

    private static func request(_ expression: String, _ name: String, _ replacement: String) throws -> EngineRequest {
        EngineRequest(
            operation: .substitute, expression: try Typed.structure(expression),
            arguments: [try Typed.structure("\"\(name)\""), try Typed.structure(replacement)])
    }

    private static func result(_ expression: String) throws -> Answer {
        .result(EngineResult(EngineResult.Form(try Typed.structure(expression)), check: .unchecked))
    }

    @Test func theLineSaysWhatWasPutInPlaceOfWhatAndAsksTheEngineForIt() async throws {
        let square = #"["add",["pow","x",2],1]"#
        for replacement in ["2", #"["add","a",1]"#, #"["add","x",1]"#] {
            let made = try #require(try await Self.substituting(replacement, for: "x", in: [square]).lines.last)
            #expect(made.state == .waiting(try Self.request(square, "x", replacement)))
            let shown = try #require(made.origin?.replacement)
            #expect(try shown.read() == (try Typed.structure(#"["eq","x",\#(replacement)]"#)))
        }
        let made = try #require(try await Self.substituting("2", for: "x", in: [square]).lines.last?.origin)
        #expect(OperationTable.badge(of: made.operation, arguments: made.arguments) == "Substitute for x")
        #expect(made.replacement?.spokenForm() == "x equals 2")
        #expect(Origin(operation: .factor, arguments: [], source: LineID(1)).replacement == nil)
    }

    @Test func aBadgeIsGivenAReplacementOnlyWhenItAsksForOne() throws {
        let (worksheet, whole) = try OperationLineTests.typed(#"["add",["pow","x",2],1]"#)
        let source = worksheet.lines[0]
        let substitute = try OperationLineTests.offer("Substitute for x", on: whole, of: source)
        let factor = try OperationLineTests.offer("Factor", on: whole, of: source)
        let two = try Typed.structure("2")
        #expect(throws: ChangeRefusal.notOffered) { try worksheet.operating(substitute, on: whole, in: source.id) }
        #expect(throws: ChangeRefusal.notOffered) {
            try worksheet.operating(factor, replacement: two, on: whole, in: source.id)
        }
        #expect(Replacement(factor, on: whole, in: source.id) == nil)
        #expect(Replacement(substitute, on: whole, in: source.id)?.head.spokenForm().hasPrefix("x equals") == true)
    }

    @Test func whatIsPutInPlaceIsAnyExpressionAndNothingElse() throws {
        #expect(try Replacement.read(.empty) == nil)
        for expression in ["2", #""a""#, #"["add","a",1]"#, #"["constant","pi"]"#, #"["integral","x","x",0,1]"#] {
            #expect(try Replacement.read(try Typed.tree(expression)) == (try Typed.structure(expression)))
        }
        for expression in [
            #"["eq","x",2]"#, #"["lt","x",2]"#, #"["gt","x",2]"#, #"["le","x",2]"#, #"["ge","x",2]"#,
            #"["define","a",2]"#, #"["matrix",[1,2]]"#, #"["tuple",1,2]"#,
            #"["lt",["lt",1,"x"],2]"#, #"["system",["eq","x",2],["eq","y",3]]"#,
        ] {
            #expect(throws: LineError.notAnExpression, "\(expression)") {
                try Replacement.read(try Typed.tree(expression))
            }
        }
        let refusal = #expect(throws: LineError.self) { try Replacement.read(try Typed.unfinished()) }
        guard case .unreadable = refusal else {
            Issue.record("a line part way through reads")
            return
        }
    }

    @Test func aNameTheWorksheetDefinesIsReadInTheReplacementAsInAnyLine() async throws {
        let product = #"["mul","a","x"]"#
        let worksheet = try await Self.substituting(#"["add","a",1]"#, for: "x", in: [#"["define","a",5]"#, product])
        let made = worksheet.lines[2]
        #expect(made.state == .waiting(try Self.request(#"["mul",5,"x"]"#, "x", #"["add",5,1]"#)))
        #expect(try made.origin?.replacement?.read() == (try Typed.structure(#"["eq","x",["add","a",1]]"#)))
        // A lone name that is defined goes in place as its value too.
        let lone = try await Self.substituting(#""a""#, for: "x", in: [#"["define","a",5]"#, #"["pow","x",2]"#])
        #expect(lone.lines[2].state == .waiting(try Self.request(#"["pow","x",2]"#, "x", "5")))
        // It is asked again when the value changes.
        let answered = worksheet.answering(
            made.id, try Self.request(#"["mul",5,"x"]"#, "x", #"["add",5,1]"#), with: try Self.result("30"))
        #expect(answered.lines[2].state.sentence == nil && answered.asking.map(\.line) != [made.id])
        let changed = try await answered.changing(
            .editLine(answered.lines[0].id, try Typed.tree(#"["define","a",6]"#)))
        #expect(changed.lines[2].state == .waiting(try Self.request(#"["mul",6,"x"]"#, "x", #"["add",6,1]"#)))
    }

    @Test func aDefinedNameWithNoValueYetOrNoneAtAllIsSaidOfTheReplacementAsOfAnyLine() async throws {
        let square = #"["pow","x",2]"#
        let waiting = try await Self.substituting(#""a""#, for: "x", in: [#"["define","a",["sqrt",2]]"#, square])
        let name = try VariableTests.name("a")
        #expect(waiting.lines[2].state == .waitingForInput(name))
        let failed = try await Self.substituting(#""a""#, for: "x", in: [#"["define","a",["div",1,0]]"#, square])
        #expect(failed.lines[2].state == .refused(.inputFailed(name)))
        let variable = try await Self.substituting("2", for: "x", in: [#"["define","x",5]"#, square])
        #expect(variable.lines[2].state == .refused(.variableIsDefined(try VariableTests.name("x"))))
    }

    @Test func theLineIsSavedAndReopenedWithWhatWasPutInPlaceAndItsAnswer() async throws {
        let square = #"["add",["pow","x",2],1]"#
        let made = try await Self.substituting(#"["add","a",1]"#, for: "x", in: [square])
        let request = try Self.request(square, "x", #"["add","a",1]"#)
        let answered = made.answering(made.lines[1].id, request, with: try Self.result(#"["pow","a",2]"#))
        #expect(answered.lines[1].state == .answered(try Self.result(#"["pow","a",2]"#), for: request))
        let read = try Worksheet(saved: try answered.saved())
        #expect(read.lines[1] == answered.lines[1])
        #expect(try read.lines[1].origin?.replacement?.read() == (try Typed.structure(#"["eq","x",["add","a",1]]"#)))
    }

    @Test func anAnswerAskedWithANamesValueInPlaceIsNotSavedAndIsAskedAgain() async throws {
        let square = #"["pow","x",2]"#
        let made = try await Self.substituting(#""a""#, for: "x", in: [#"["define","a",5]"#, square])
        let request = try Self.request(square, "x", "5")
        let answered = made.answering(made.lines[2].id, request, with: try Self.result("25"))
        #expect(answered.lines[2].state == .answered(try Self.result("25"), for: request))
        let read = await Settling.natively(try Worksheet(saved: try answered.saved()))
        #expect(read.lines[2].state == .waiting(request))
        #expect(read.lines[2].origin == answered.lines[2].origin)
    }
}
