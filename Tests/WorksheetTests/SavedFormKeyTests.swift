import EngineInterface
import ExpressionCore
import Operations
import Testing

@testable import Worksheet

/// Every key the saved form writes is one its reader takes: each table a key
/// comes from is walked whole, so a key added to one is held to this.
struct SavedFormKeyTests {
    @Test func aLineMadeByEachOperationIsReadBackWithItsAnswer() async throws {
        let typed = try await Worksheet().typing(#"["add",1,"x"]"#)
        let source = typed.lines[0]
        let answer = Answer.result(
            EngineResult(EngineResult.Form(try Typed.structure(#"["add","x",1]"#)), check: .symbolic))
        #expect(OperationTable.operations.map(\.id) == OperationID.allCases)
        for operation in OperationTable.operations {
            let example = try #require(operation.examples.first)
            let origin = Origin(operation: operation.id, arguments: example.arguments, source: source.id)
            let made = try typed.applying(
                .insertLine(source.expression, origin: origin, section: typed.sections[0].id, index: 1))
            let request = EngineRequest(
                operation: operation.id, expression: try source.expression.read(), arguments: example.arguments)
            let worksheet = made.answering(made.lines[1].id, request, with: answer)
            #expect(worksheet.lines[1].state == .answered(answer, for: request), "\(operation.id)")
            let saved = try worksheet.saved()
            #expect(SavedExample.refusal(saved) == "read", "\(operation.id)")
            let read = try? Worksheet(saved: saved)
            #expect(read?.lines[1] == worksheet.lines[1], "\(operation.id)")
        }
    }

    @Test func anAnswerWithEachSentenceAndEachCheckIsReadBack() async throws {
        let typed = try await Worksheet().typing(#"["sqrt",2]"#)
        let request = try WorksheetModelTests.simplify(#"["sqrt",2]"#)
        let form = EngineResult.Form(request.expression)
        let answers =
            Sentence.allCases.filter { !SavedForm.notKept.contains($0) }.map { Answer.failed($0) }
            + EngineResult.Check.allCases.map { .result(EngineResult(form, check: $0)) }
        for answer in answers {
            let worksheet = typed.answering(typed.lines[0].id, request, with: answer)
            #expect(try Worksheet(saved: try worksheet.saved()).lines[0].state == .answered(answer, for: request))
        }
    }

    @Test func greekNamesAndEachConstantAreReadBackInALineAndInAnOperationsArguments() async throws {
        let constants = Constant.allCases.map { #"["constant","\#($0.rawValue)"]"# }.joined(separator: ",")
        let typed = try await Worksheet().typing(#"["add","αβ","Ω",\#(constants)]"#)
        let source = typed.lines[0]
        let origin = Origin(
            operation: .substitute,
            arguments: [try Typed.structure(#""αβ""#), try Typed.structure(#"["add","ω",\#(constants)]"#)],
            source: source.id)
        let worksheet = try typed.applying(
            .insertLine(source.expression, origin: origin, section: typed.sections[0].id, index: 1))
        #expect(try Worksheet(saved: try worksheet.saved()).lines == worksheet.lines)
    }

    @Test func aPlotThatIsNoneAWorksheetGivesIsLetGoAndItsLineIsKept() async throws {
        let typed = try await Worksheet().typing(#""x""#, #"["mul",2,"x"]"#)
        let plotted = try typed.applying(.plotLine(typed.lines[0].id)).applying(.plotLine(typed.lines[1].id))
        let saved = SavedExample.text(try plotted.saved())
        #expect(try Worksheet(saved: SavedExample.bytes(saved)).lines.map(\.plot) == [0, 1])
        for (value, plot) in [
            ("0", 0), ("999", 999), ("1000", nil), ("-1", nil), ("99999999999999999999", nil), ("1.5", nil),
            (#""amber""#, nil), ("null", nil), ("", nil),
        ] {
            let read = try Worksheet(
                saved: SavedExample.bytes(saved.replacing(#""plot":1"#, with: #""plot":\#(value)"#)))
            #expect(read.lines.map(\.plot) == [0, plot], "\(value)")
            #expect(read.lines.map(\.expression) == typed.lines.map(\.expression), "\(value)")
        }
    }

    @Test func aRangeThatIsNoneASliderHasIsLetGoAndItsLineIsKept() async throws {
        let plotted = try await SliderTests.plotted(["a:2", "a*x"], [1])
        let range = try SliderRange(from: "-0.5", to: "12")
        let saved = SavedExample.text(try plotted.applying(.setRange(plotted.lines[0].id, range)).saved())
        #expect(saved.contains(#","range":"-0.5:12""#))
        #expect(try Worksheet(saved: SavedExample.bytes(saved)).sliders.map(\.range) == [range])
        for value in [
            #""12:-0.5""#, #""1:1""#, #""0:1000000000""#, #""0""#, #""0:1:2""#, #""a:b""#, "7", "null", "", #""0:1"0"#,
        ] {
            let read = try Worksheet(
                saved: SavedExample.bytes(saved.replacing(#""range":"-0.5:12""#, with: #""range":\#(value)"#)))
            #expect(read.sliders.map(\.range) == [.starting] && read.lines[0].range == nil, "\(value)")
            #expect(read.lines.map(\.expression) == plotted.lines.map(\.expression), "\(value)")
        }
    }
}
