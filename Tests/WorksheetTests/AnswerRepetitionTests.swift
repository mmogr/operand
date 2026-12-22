import EngineInterface
import ExpressionCore
import Testing

@testable import Worksheet

/// An answer that says only the line again, as `x² − 1` given back as it
/// was, is not drawn a second time; one that differs in any way is.
@Suite(.timeLimit(.minutes(1)))
struct AnswerRepetitionTests {
    /// The worksheet with `typed` answered by the engine with `answer`.
    static func answered(_ typed: String, with answer: String) async throws -> Line {
        let worksheet = try await Worksheet().typing(typed)
        guard case .waiting(let request) = worksheet.lines[0].state else {
            throw AnswerRepetitionError.notWaiting
        }
        let result = EngineResult(EngineResult.Form(try Typed.structure(answer)), check: .unchecked)
        return worksheet.answering(worksheet.lines[0].id, request, with: .result(result)).lines[0]
    }

    @Test func xSquaredLessOneGivenBackAsItWasRepeatsTheLine() async throws {
        let square = #"["add",["pow","x",2],-1]"#
        let line = try await Self.answered(square, with: square)
        #expect(try line.expression.read() == (try Typed.structure(square)))
        #expect(line.answerRepeatsTheLine)
        let defined = try await Self.answered(#"["define","y",\#(square)]"#, with: square)
        #expect(defined.answerRepeatsTheLine)
    }

    @Test func twoXPlusXGivenAsThreeXDoesNotRepeatTheLine() async throws {
        let line = try await Self.answered(#"["add",["mul",2,"x"],"x"]"#, with: #"["mul",3,"x"]"#)
        #expect(!line.answerRepeatsTheLine)
    }

    @Test func aThirdWithItsDecimalAndALineWithNoAnswerDoNotRepeatTheLine() async throws {
        let worksheet = try await Worksheet().typing(#"["div",1,3]"#, #"["add","x",1]"#)
        #expect(worksheet.lines[0].state.forms.count > 1 && !worksheet.lines[0].answerRepeatsTheLine)
        #expect(!worksheet.lines[1].answerRepeatsTheLine)
    }
}

enum AnswerRepetitionError: Error {
    case notWaiting
}
