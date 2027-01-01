import EngineInterface
import ExpressionCore
import TestSupport
import Testing

@testable import Worksheet

/// What a name stands for on the lines below, by what its line's answer says: the
/// answer where that is one case that holds always and is all there is, and otherwise
/// what was typed, never one of several cases.
struct NameBelowTests {
    private static let asked = #"["add","b","b"]"#
    private static let answer = #"["mul",2,"b"]"#

    private static func forms(_ expression: String, isApproximate: Bool = false) throws -> EngineResult.Case.Content {
        .forms([.init(try structure(expression), isApproximate: isApproximate)], .symbolic, [])
    }

    private static func structure(_ expression: String) throws -> Structure {
        try Structure.decodeExpression(in: Array(expression.utf8), at: 0, ofAnAnswer: true).structure
    }

    private static func condition(_ encoded: String) throws -> EngineResult.Condition {
        try EngineResult.Condition.decode(in: Array(encoded.utf8), at: 0).condition
    }

    private static func result(_ cases: [EngineResult.Case], isWhole: Bool) throws -> EngineResult {
        try #require(EngineResult(cases: cases, isWhole: isWhole))
    }

    /// What the line `F + 1` does below `F := b + b`, once that has the answer.
    private static func below(_ result: EngineResult) async throws -> LineState {
        let typed = try await Worksheet().typing(#"["define","F",\#(asked)]"#, #"["add","F",1]"#)
        let request = try RecalculationTests.ask(asked)
        let answered = typed.answering(typed.lines[0].id, request, with: .result(result))
        #expect(answered.lines[0].state == .answered(.result(result), for: request))
        return answered.lines[1].state
    }

    @Test func aNameStandsForAWholeAnswerOfOneCaseAndElseForWhatWasTyped() async throws {
        let forms = try Self.forms(Self.answer)
        let (isNot0, is0) = (try Self.condition(#"[["ne","b",0]]"#), try Self.condition(#"[["eq","b",0]]"#))
        let some = try Self.condition(#"[["some","b"]]"#)
        let whole = try Self.result([.init(forms)], isWhole: true)
        #expect(try await Self.below(whole) == .waiting(try RecalculationTests.ask(#"["add",\#(Self.answer),1]"#)))
        let free = try Self.forms(#"["eq","x",["mul",2,["free",1]]]"#)
        let others: [String: EngineResult] = [
            "one case, and others are not given": try Self.result([.init(forms)], isWhole: false),
            "one case, where b is not 0": try Self.result([.init(forms, where: isNot0)], isWhole: false),
            "one case, for some values of b": try Self.result([.init(forms, where: some)], isWhole: false),
            "two cases, and all there is": try Self.result(
                [.init(forms, where: isNot0), .init(try Self.forms("0"), where: is0)], isWhole: true),
            "a case, and none where b is 0": try Self.result(
                [.init(forms, where: isNot0), .init(.sentence(.notDefined), where: is0)], isWhole: true),
            "one case, with a number left free": try Self.result([.init(free)], isWhole: true),
        ]
        let typed = try RecalculationTests.ask(#"["add",\#(Self.asked),1]"#)
        for (name, result) in others { #expect(try await Self.below(result) == .waiting(typed), "\(name)") }
    }

    /// A line that has no value, or only a rounded one, gives a line that uses its name
    /// neither, as it did.
    @Test func aNameWhoseLineHasNoValueOrARoundedOneIsNotUsed() async throws {
        let name = try #require(Name("F"))
        #expect(try await Self.below(EngineResult(.notDefined)) == .refused(.inputFailed(name)))
        let rounded = try Self.result([.init(try Self.forms(#"["decimal",15,1]"#, isApproximate: true))], isWhole: true)
        #expect(try await Self.below(rounded) == .refused(.holdsRounded(name)))
    }

    /// Nothing is drawn of an answer the app has no way to show yet, and the line says so,
    /// where what it has a way to show is drawn as it is.
    @Test func anAnswerIsShownWholeOrTheLineSaysItCannotBe() throws {
        for example in ReplyCases.held {
            let request = try EngineRequest(encoded: example.request)
            guard case .result(let result) = try EngineReply(encoded: example.reply, to: request) else { continue }
            let state = LineState.answered(.result(result), for: request)
            #expect(state.forms.isEmpty == (state.sentence != nil), "\(example.name)")
            #expect(state.formsToAsk == nil || state.forms.count == 1, "\(example.name)")
            if state.forms.isEmpty { #expect(state.condition == nil && state.remark.isEmpty, "\(example.name)") }
        }
    }
}
