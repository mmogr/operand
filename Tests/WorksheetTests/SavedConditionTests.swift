import EngineInterface
import ExpressionCore
import TestSupport
import Testing

@testable import Worksheet

/// Where an answer holds in a saved worksheet: version 8 alone writes it.
struct SavedConditionTests {
    @Test func theVersionEightFixtureReadsAsTheWorksheetItSaves() async throws {
        let committed = try CommittedFile.bytes("fixtures/worksheet-version-8.json")
        let worksheet = try await SavedExample.worksheet(asIn: 8)
        let read = try Worksheet(saved: committed)
        #expect(await Settling.natively(read) == worksheet)
        #expect(try read.saved() == committed)
        #expect(try worksheet.saved() == committed)
        #expect(read.lines[8].state.remark == SavedExample.unnamed)
        #expect(read.lines[8].state.condition == ConditionForm(try Typed.condition(SavedExample.condition)))
    }

    private static func worksheet(_ condition: String?) async throws -> Worksheet {
        let typed = try await Worksheet().typing(#"["sqrt",8]"#)
        guard case .waiting(let request) = typed.lines[0].state else { return typed }
        let form = EngineResult.Form(try Typed.structure(#"["eq","x","b"]"#))
        let result = EngineResult(
            form, check: .symbolic, remark: [.realSolutionsOnly], onlyWhere: try condition.map(Typed.condition))
        return typed.answering(typed.lines[0].id, request, with: .result(result))
    }

    @Test func onlyAWorksheetWithAnAnswerThatSaysWhereItHoldsIsWrittenInVersionEight() async throws {
        for (name, condition) in ConditionCases.held {
            let worksheet = try await Self.worksheet(condition)
            let saved = SavedExample.text(try worksheet.saved())
            #expect(saved.hasPrefix(#"{"version":8,"#), "\(name)")
            #expect(saved.contains(#","remarks":["real-solutions-only"],"only-where":\#(condition)}"#), "\(name)")
            #expect(try Worksheet(saved: SavedExample.bytes(saved)).lines[0].state == worksheet.lines[0].state)
        }
        let without = SavedExample.text(try await Self.worksheet(nil).saved())
        #expect(without.hasPrefix(#"{"version":4,"#) && without.contains(#""remark":"real-solutions-only""#))
    }

    /// What is none, and any in a version that writes none, let the answer go, and
    /// the line asks again.
    @Test func whatIsNoConditionIsLetGoWithItsAnswerAndTheLineAsksAgain() async throws {
        let condition = #"["a","b"]"#
        let saved = SavedExample.text(try await Self.worksheet(condition).saved())
        #expect(try Worksheet(saved: SavedExample.bytes(saved)).asking.isEmpty)
        for (name, refused) in ConditionCases.refused {
            let changed = saved.replacing(condition, with: refused)
            #expect(try Worksheet(saved: SavedExample.bytes(changed)).asking.count == 1, "\(name)")
        }
        let earlier = saved.replacing(#"{"version":8,"#, with: #"{"version":7,"#)
        #expect(try Worksheet(saved: SavedExample.bytes(earlier)).asking.count == 1)
    }

    @Test func anAnswerKeepsWhereItHoldsAsItsOtherFormsAreTakenIn() async throws {
        let worksheet = try await Self.worksheet(#"[["ge","b",0]]"#)
        guard case .answered(.result(let held), let request) = worksheet.lines[0].state else {
            Issue.record("the line has no answer")
            return
        }
        let other = EngineResult.Form(try Typed.structure(#"["eq","x",["decimal",15,1]]"#), isApproximate: true)
        let found = EngineResult(held.forms[0], otherForms: [other], check: .unchecked)
        let taken = worksheet.takingForms(worksheet.lines[0].id, of: request, found)
        #expect(taken.lines[0].state.forms.count == 2)
        #expect(taken.lines[0].state.condition == worksheet.lines[0].state.condition)
        #expect(taken.lines[0].state.condition != nil)
    }
}
