import EngineInterface
import ExpressionCore
import TestSupport
import Testing

@testable import Worksheet

/// A name whose line's answer says where it holds stands for what was typed
/// on the lines below, so the engine is asked with that in it, and says
/// where each of them holds. With the answer alone it would not be said.
struct ConditionedNameTests {
    /// The examples' lines typed one below another, with the engine's answers.
    private static func answered() async throws -> Worksheet {
        let examples = try ConditionedNameExample.all()
        let script = examples.map {
            ($0.request, $0.result.map(ScriptedEngine.Reply.result) ?? .failure(.couldNotDoThis))
        }
        let engine = ScriptedEngine(script: Dictionary(script) { first, _ in first })
        var worksheet = Worksheet()
        for example in examples { worksheet = try await worksheet.typing(example.line) }
        return await RecalculationTests.settle(worksheet, Recalculation(EngineQueue(engine)))
    }

    private static func isShown(_ line: Line, as example: ConditionedNameExample) -> Bool {
        let answer = example.result.map(Answer.result) ?? .failed(.couldNotDoThis)
        return line.state == .answered(answer, for: example.request)
    }

    @Test func aLineThatUsesSuchANameAsksWithWhatWasTypedAndSaysWhereItHolds() async throws {
        let (worksheet, examples) = (try await Self.answered(), try ConditionedNameExample.all())
        #expect(worksheet.lines.count == examples.count)
        for (line, example) in zip(worksheet.lines, examples) {
            #expect(Self.isShown(line, as: example), "\(example.line)")
            #expect((line.state.condition != nil) == (example.result != nil), "\(example.line)")
        }
    }

    @Test func aWorksheetOpenedAgainKeepsTheConditionsAndALineTypedThenAsksTheSame() async throws {
        let (worksheet, examples) = (try await Self.answered(), try ConditionedNameExample.all())
        let opened = await Settling.natively(try Worksheet(saved: try worksheet.saved()))
        for (line, example) in zip(opened.lines, examples) {
            // That the engine could not do a line is not saved: the line asks again.
            let isAsked = example.result == nil && line.state == .waiting(example.request)
            #expect(isAsked || Self.isShown(line, as: example), "\(example.line)")
        }
        for example in [examples[3], examples[6]] {
            let typed = try await opened.typing(example.line)
            #expect(typed.lines.last?.state == .waiting(example.request), "\(example.line)")
        }
    }

    @Test func itIsSoOfAnyAnswerWithAConditionAndOfNoneWithout() async throws {
        for (name, condition) in ConditionCases.held.map({ ($0.name, Optional($0.encoded)) }) + [("none", nil)] {
            let asked = try RecalculationTests.ask(#"["add","b","b"]"#)
            let result = EngineResult(
                .init(try Typed.structure(#"["mul",2,"b"]"#)), check: .symbolic,
                onlyWhere: try condition.map(Typed.condition))
            let typed = try await Worksheet().typing(#"["define","F",["add","b","b"]]"#, #"["add","F",1]"#)
            let worksheet = typed.answering(typed.lines[0].id, asked, with: .result(result))
            let used = condition == nil ? #"["mul",2,"b"]"# : #"["add","b","b"]"#
            #expect(
                worksheet.lines[1].state == .waiting(try RecalculationTests.ask(#"["add",\#(used),1]"#)), "\(name)")
        }
    }
}
