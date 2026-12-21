import EngineInterface
import ExpressionCore
import TestSupport
import Testing

@testable import Worksheet

/// Definitions moved, typed part way, used through nested templates, or
/// given a value by the engine that holds a name defined below.
@Suite(.timeLimit(.minutes(1)))
struct DefinitionEdgeTests {
    @Test func aDefinitionMovedAboveItsUseGivesItAValueAndMovedBackLeavesItAName() async throws {
        let worksheet = try await Worksheet().typing(#"["add","x",1]"#, #"["define","x",2]"#)
        let (section, definition) = (worksheet.sections[0].id, worksheet.lines[1].id)
        #expect(worksheet.lines[0].state == .waiting(try WorksheetModelTests.simplify(#"["add","x",1]"#)))
        let moved = try await worksheet.changing(.moveLine(definition, section: section, index: 0))
        #expect(moved.lines[1].state == (try VariableTests.number(#"["add",2,1]"#)))
        let back = try await moved.changing(.moveLine(definition, section: section, index: 1))
        #expect(back.lines[0].state == .waiting(try WorksheetModelTests.simplify(#"["add","x",1]"#)))
    }

    @Test func anEnginesValueThatHoldsANameDefinedBelowIsRefusedWhereItIsUsed() async throws {
        let asked = try RecalculationTests.ask(#"["add","b",1]"#)
        let engine = ScriptedEngine(script: [asked: .result(try RecalculationTests.result(#"["add","b",1]"#))])
        let typed = try await Worksheet().typing(
            #"["define","a",["add","b",1]]"#, #"["define","b",2]"#, #"["add","a","b"]"#)
        let settled = await RecalculationTests.settle(typed, Recalculation(EngineQueue(engine)))
        #expect(
            settled.lines[0].state == .answered(.result(try RecalculationTests.result(#"["add","b",1]"#)), for: asked))
        #expect(
            settled.lines[2].state
                == .refused(.definedBelow(try VariableTests.name("a"), uses: try VariableTests.name("b"))))
    }

    @Test func aValueIsCapturedThroughNestedTemplatesByAnyVariableAroundIt() async throws {
        let worksheet = try await Worksheet().typing(
            #"["define","y","t"]"#, #"["sum",["sum","y","k",1,2],"t",1,3]"#,
            #"["sum",["limit","y","k",0],"t",1,3]"#, #"["sum",["sum","y","k",1,2],"j",1,3]"#)
        let captured = LineState.refused(.captured(try VariableTests.name("y"), variable: try VariableTests.name("t")))
        #expect(worksheet.lines[1].state == captured && worksheet.lines[2].state == captured)
        #expect(
            worksheet.lines[3].state
                == .waiting(try WorksheetModelTests.simplify(#"["sum",["sum","t","k",1,2],"j",1,3]"#)))
    }

    @Test func aDefinitionPartWayThroughBeingTypedDefinesNothing() async throws {
        let x = try VariableTests.name("x")  // swiftlint:disable:this identifier_name
        let unfinished = try ExpressionTree(
            root: Slot([Node(id: NodeID(1), kind: .name(x)), Node(id: NodeID(2), kind: .defines)]))
        let leftOut = try ExpressionTree(
            root: Slot([Node(id: NodeID(1), kind: .defines), Node(id: NodeID(2), kind: .digit(Digit(3)!))]))
        let typed = try await Worksheet().typing(#"["define","x",1]"#, "0", "0", #"["add","x",1]"#)
        let worksheet = try await typed.changing(.editLine(typed.lines[1].id, unfinished))
            .changing(.editLine(typed.lines[2].id, leftOut))
        for line in worksheet.lines[1...2] {
            guard case .refused(.unreadable(let refusal)) = line.state else {
                Issue.record("a definition part way typed is not refused")
                continue
            }
            #expect(refusal.reason == .missingOperand)
        }
        #expect(worksheet.lines[3].state == (try VariableTests.number(#"["add",1,1]"#)))
        let alone = try await Worksheet().changing(
            .insertLine(unfinished, origin: nil, section: SectionID(1), index: 0)
        )
        .typing(#"["add","x",1]"#)
        #expect(alone.lines[1].state == .waiting(try WorksheetModelTests.simplify(#"["add","x",1]"#)))
    }
}
