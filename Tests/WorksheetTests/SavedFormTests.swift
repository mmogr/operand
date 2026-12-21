import EngineInterface
import ExpressionCore
import Testing

@testable import Worksheet

/// A worksheet has one saved form, with a version: it is saved and read
/// back the same, with the engine's answers, and version 1 is read forever
/// after. Reading works nothing out: what the native arithmetic answers is
/// worked out afterwards, by the recalculation.
struct SavedFormTests {
    @Test func theVersionOneFixtureReadsAsTheWorksheetItSaves() async throws {
        let committed = try SavedExample.committed()
        let worksheet = try await SavedExample.worksheet()
        let read = try Worksheet(saved: committed)
        #expect(await Settling.natively(read) == worksheet)
        #expect(try read.saved() == committed)
        #expect(try worksheet.saved() == committed)
    }

    @Test func aWorksheetIsReadBackWithTheEnginesAnswersAndWorksOutTheRestAgain() async throws {
        let worksheet = try await SavedExample.worksheet()
        let read = try Worksheet(saved: try worksheet.saved())
        let half = try WorksheetModelTests.simplify(#"["div",1,2]"#)
        let waiting = try WorksheetModelTests.simplify(#"["add","y",1]"#)
        #expect(read.asking.map(\.request) == [half, waiting])
        #expect(read.lines[2].state == .waitingForInput(try VariableTests.name("x")))
        let worked = await Settling.natively(read)
        #expect(worked == worksheet)
        #expect(worked.asking.map(\.request) == [waiting])
        #expect(worked.lines[0].state == (try VariableTests.number(#"["div",1,2]"#)))
        #expect(read.lines[3].state.sentence == "This is not defined.")
        #expect(read.lines[1].state == worksheet.lines[1].state)
        #expect(read.sections[0].title == #"Kräfte "net" \ N"#)
        #expect(read.nextIdentity == worksheet.nextIdentity)
    }

    @Test func anAnswerIsTakenBackOnlyForTheSameQuestionAndOnlyFromTheEngine() async throws {
        let saved = SavedExample.text(try await SavedExample.worksheet().saved())
        let asked = #"{"asked":["sqrt",2],"forms":"#
        #expect(saved.contains(asked))
        let changed = try Worksheet(
            saved: SavedExample.bytes(saved.replacing(asked, with: #"{"asked":["sqrt",3],"forms":"#)))
        #expect(changed.lines[1].state == .waiting(try WorksheetModelTests.simplify(#"["sqrt",2]"#)))
        #expect(changed.lines[2].state == .waitingForInput(try VariableTests.name("a")))
        let unknown = try Worksheet(
            saved: SavedExample.bytes(saved.replacing(#""failed":"not-defined""#, with: #""failed":"planted""#)))
        #expect(unknown.lines[3].state == .waiting(try WorksheetModelTests.simplify(#"["ln",0]"#)))
        let malformed = try Worksheet(
            saved: SavedExample.bytes(saved.replacing(#""checked":true"#, with: #""checked":1"#)))
        #expect(malformed.lines[8].state == .waiting(try Self.solve()))
        // A line the native arithmetic answers is worked out again, whatever is kept for it.
        let one = try await Worksheet().typing(#"["add",1,1]"#)
        let planted = SavedExample.text(try one.saved()).replacing(
            #"]}}]}]}"#,
            with:
                #"]},"answer":{"asked":["add",1,1],"forms":[{"expression":3,"approximate":false}],"checked":true}}]}]}"#
        )
        #expect(planted.contains("answer"))
        let read = try Worksheet(saved: SavedExample.bytes(planted))
        #expect(read.lines[0].state == .waiting(try WorksheetModelTests.simplify(#"["add",1,1]"#)))
        #expect(await Settling.natively(read).lines[0].state == (try VariableTests.number(#"["add",1,1]"#)))
    }

    @Test func aSentenceAboutTheEngineRatherThanTheQuestionIsNotKept() async throws {
        let typed = try await Worksheet().typing(#"["sqrt",2]"#, #"["sqrt",3]"#, #"["sqrt",5]"#)
        var worksheet = typed
        for (line, sentence) in zip(typed.lines, [Sentence.engineDidNotLoad, .couldNotDoThis, .noSolution]) {
            let request = try WorksheetModelTests.simplify(
                SavedExample.text(try line.expression.read().encodedExpression()))
            worksheet = worksheet.answering(line.id, request, with: .failed(sentence))
        }
        #expect(
            worksheet.lines.map(\.state.sentence) == [
                Sentence.engineDidNotLoad.text, Sentence.couldNotDoThis.text, Sentence.noSolution.text,
            ])
        let saved = SavedExample.text(try worksheet.saved())
        #expect(
            !saved.contains("engine-did-not-load") && !saved.contains("could-not-do-this")
                && saved.contains("no-solution"))
        let read = try Worksheet(saved: SavedExample.bytes(saved))
        #expect(read.asking.map(\.line) == [typed.lines[0].id, typed.lines[1].id])
        #expect(read.lines[2].state == worksheet.lines[2].state)
        let planted = saved.replacing(#""failed":"no-solution""#, with: #""failed":"engine-did-not-load""#)
        #expect(try Worksheet(saved: SavedExample.bytes(planted)).asking.count == 3)
    }

    @Test func readingWorksNothingOutSoALongLineOfFractionsIsReadAtOnce() async throws {
        // 1/2 + 1/3 + … + 1/1201, which the native arithmetic takes seconds
        // over in a debug build.
        let sum = Structure.operation(
            .add,
            (2...1_201).map {
                .operation(.div, [.whole(WholeNumber(digits: "1")!), .whole(WholeNumber(digits: "\($0)")!)])
            })
        let tree = try ExpressionTree(writing: sum, ids: IdentitySource())
        var worksheet = Worksheet()
        worksheet.sections[0].lines = (2...4).map { Line(id: LineID($0), expression: tree, origin: nil) }
        worksheet.nextIdentity = 5
        let saved = try worksheet.saved()
        var read: Worksheet?
        let elapsed = ContinuousClock().measure { read = try? Worksheet(saved: saved) }
        #expect(elapsed < .seconds(1))
        #expect(
            read?.lines.map(\.state)
                == Array(
                    repeating: .waiting(EngineRequest(operation: .simplify, expression: sum, arguments: [])), count: 3))
    }

    private static func solve() throws -> EngineRequest {
        EngineRequest(
            operation: .solve, expression: try Typed.structure(#"["eq",["add",["mul",2,"y"],3],7]"#),
            arguments: [try Typed.structure(#""y""#)])
    }

}
