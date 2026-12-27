import EngineInterface
import ExpressionCore
import TestSupport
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
        return worksheet.answering(worksheet.lines[0].id, request, with: try result(answer)).lines[0]
    }

    /// The engine's answer whose one form is `answer`.
    private static func result(_ answer: String) throws -> Answer {
        .result(EngineResult(EngineResult.Form(try Typed.structure(answer)), check: .unchecked))
    }

    @Test func xSquaredLessOneGivenBackAsItWasRepeatsTheLine() async throws {
        let square = #"["add",["pow","x",2],-1]"#
        let line = try await Self.answered(square, with: square)
        #expect(try line.expression.read() == (try Typed.structure(square)))
        #expect(line.answerRepeatsTheLine)
        let defined = try await Self.answered(#"["define","y",\#(square)]"#, with: square)
        #expect(defined.answerRepeatsTheLine)
    }

    /// Where it holds is said beneath the answer, so an answer with that is drawn.
    @Test func anAnswerThatSaysWhereItHoldsIsDrawnThoughItRepeatsTheLine() async throws {
        let square = #"["add",["pow","x",2],-1]"#
        let worksheet = try await Worksheet().typing(square)
        guard case .waiting(let request) = worksheet.lines[0].state else { throw AnswerRepetitionError.notWaiting }
        let form = EngineResult.Form(try Typed.structure(square))
        let held = EngineResult(form, check: .unchecked, onlyWhere: try Typed.condition(#"[["ne","x",0]]"#))
        let line = worksheet.answering(worksheet.lines[0].id, request, with: .result(held)).lines[0]
        #expect(line.state.condition != nil)
        #expect(!line.answerRepeatsTheLine)
    }

    @Test func oneLessTwoXGivenBackAsItWasRepeatsTheLineAndNineLessEightXIsDrawnSo() async throws {
        let typed = try CoefficientExample.typed()
        let line = try await Self.answered(#"["add",1,["mul",-2,"x"]]"#, with: typed.answer)
        #expect(line.state == .answered(try Self.result(typed.answer), for: typed.request))
        #expect(try Self.drawn(line) == typed.drawn)
        #expect(line.answerRepeatsTheLine)
        // 9 − xa, with a := 8 above it.
        let worked = try CoefficientExample.worked()
        let worksheet = try await Worksheet().typing(#"["define","a",8]"#, #"["add",9,["mul",-1,"x","a"]]"#)
        #expect(worksheet.lines[1].state == .waiting(worked.request))
        let answered = worksheet.answering(worksheet.lines[1].id, worked.request, with: try Self.result(worked.answer))
        #expect(try Self.drawn(answered.lines[1]) == worked.drawn)
        #expect(!answered.lines[1].answerRepeatsTheLine)
    }

    /// The nodes the line's first form is drawn from.
    private static func drawn(_ line: Line) throws -> [NodeKind] {
        guard case .maths(let tree)? = line.state.forms.first?.content else { throw AnswerRepetitionError.notMaths }
        return tree.root.nodes.map(\.kind)
    }

    @Test func aFractionRepeatsTheLineWhicheverSideOfItsTopTheSignWasTyped() async throws {
        // (−2x)/3 and −(2x/3), each given back as −2x over 3 and as −1 times
        // 2x over 3. An answer without the sign is not the line again.
        let answers = [#"["div",["mul",-2,"x"],3]"#, #"["mul",-1,["div",["mul",2,"x"],3]]"#]
        for (keys, read) in zip(["-2x/3", "-(2x/3)"], answers) {
            let worksheet = try await Worksheet().keying(keys)
            #expect(try worksheet.lines[0].expression.read() == (try Typed.structure(read)))
            let line = worksheet.lines[0].id
            let request = EngineRequest(operation: .simplify, expression: try Typed.structure(read), arguments: [])
            for answer in answers + [#"["div",["mul",2,"x"],3]"#] {
                let result = EngineResult(EngineResult.Form(try Typed.structure(answer)), check: .unchecked)
                let answered = worksheet.answering(line, request, with: .result(result)).lines[0]
                #expect(answered.answerRepeatsTheLine == answers.contains(answer), "\(keys), \(answer)")
            }
        }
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
    case notMaths
}
