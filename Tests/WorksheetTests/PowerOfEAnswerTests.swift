import EngineInterface
import ExpressionCore
import Testing

@testable import Worksheet

/// A power of e in an answer is drawn as the eˣ key types it, and is asked, saved and
/// stood for by a name as the engine gave it.
@Suite(.timeLimit(.minutes(1)))
struct PowerOfEAnswerTests {
    private static func answered(
        _ typed: String, _ forms: [EngineResult.Form], onlyWhere condition: String? = nil
    ) async throws -> Worksheet {
        let worksheet = try await Worksheet().typing(typed)
        let line = worksheet.lines[0]
        guard case .waiting(let request) = line.state else { throw NoRequest() }
        let result = EngineResult(
            forms[0], otherForms: Array(forms.dropFirst()), check: .unchecked,
            onlyWhere: try condition.map { try Typed.condition($0) })
        return worksheet.answering(line.id, request, with: .result(result))
    }

    private struct NoRequest: Error {}

    private static func exact(_ expression: String) throws -> EngineResult.Form {
        .init(try Typed.structure(expression))
    }

    /// What each form of the line's answer reads as, the two sides of a rounded one alone.
    private static func shown(_ state: LineState) throws -> [Structure] {
        let trees = state.forms.flatMap { form -> [ExpressionTree] in
            switch form.content {
            case .maths(let tree): return [tree]
            case .list(let trees): return trees
            case .solutions(let solutions):
                return solutions.flatMap { solution in
                    if case .rounded(let left, let right) = solution { return [left, right] }
                    if case .exact(let tree) = solution { return [tree] }
                    return []
                }
            default: return []
            }
        }
        return try trees.map { try $0.read() }
    }

    @Test func theAnswerAndWhereItHoldsHaveItAsItIsTyped() async throws {
        let line = try await Self.answered(
            #"["derivative",["exp",["mul",2,"x"]],"x"]"#, [Self.exact(#"["mul",2,["exp",["mul",2,"x"]]]"#)],
            onlyWhere: #"[["lt","a",["exp",2]]]"#
        ).lines[0]
        let power = try Typed.structure(#"["mul",2,["pow",["constant","e"],["mul",2,"x"]]]"#)
        #expect(try Self.shown(line.state) == [power])
        guard case .statements(let statements)? = line.state.condition else { throw NoRequest() }
        #expect(statements.map(\.spokenForm) == ["a is less than the constant e squared"])
        // What was typed is as it was.
        #expect(try line.expression.read() == Typed.structure(#"["derivative",["exp",["mul",2,"x"]],"x"]"#))
        #expect(line.expression.spokenForm().contains("exponential of"))
    }

    @Test func solutionsHaveItWhetherTheyAreListedOrRounded() throws {
        let answer = #"["list",["eq","x",["exp",2]],["eq","x",["exp",3]]]"#
        let rounded = #"["list",["eq","x",["mul",["decimal",25,1],["exp","a"]]],["eq","x",["exp",3]]]"#
        let forms = [try Self.exact(answer), .init(try Typed.structure(rounded), isApproximate: true)]
        let result = EngineResult(forms[0], otherForms: [forms[1]], check: .unchecked)
        let shown = try Self.shown(.answered(.result(result), for: try RecalculationTests.ask(#"["add","x",1]"#)))
        #expect(shown.count == 5 && shown.allSatisfy { !$0.names.contains(Name("exp")!) })
    }

    /// The line again is said by a mark, however it was written; a number shows its decimal.
    @Test func anAnswerOfThePowerThatWasTypedRepeatsTheLine() async throws {
        for typed in [#"["pow",["constant","e"],"x"]"#, #"["exp","x"]"#] {
            let line = try await Self.answered(typed, [Self.exact(#"["exp","x"]"#)]).lines[0]
            #expect(line.answerRepeatsTheLine, "\(typed)")
        }
        let other = try await Self.answered(#"["pow",["constant","e"],"x"]"#, [Self.exact(#"["exp",["mul",2,"x"]]"#)])
        #expect(!other.lines[0].answerRepeatsTheLine)
        let number = try await Self.answered(#"["pow",["constant","e"],2]"#, [Self.exact(#"["exp",2]"#)]).lines[0]
        #expect(number.answerRepeatsTheLine)
        #expect(try number.decimalToAsk?.expression == Typed.structure(#"["exp",2]"#))
    }

    @Test func itIsSavedAndStoodForAsTheEngineGaveIt() async throws {
        let answer = #"["add",["exp","x"],["exp",2]]"#
        let worksheet = try await Self.answered(
            #"["define","F",["derivative",["mul","x",["exp","x"]],"x"]]"#, [Self.exact(answer)])
        let saved = try worksheet.saved()
        #expect(SavedExample.text(saved).contains(answer))
        let read = try Worksheet(saved: saved)
        #expect(read == worksheet && read.lines[0].state == worksheet.lines[0].state)
        #expect(try Self.shown(read.lines[0].state) == [Typed.structure(answer).withPowersOfE])
        // A line below that names it asks of the value it had.
        let below = try await read.typing(#"["add","F",1]"#).lines[1]
        #expect(below.state == .waiting(try RecalculationTests.ask(#"["add",\#(answer),1]"#)))
    }

    /// Two powers of e are where a curve crosses another, and the line made of them is as
    /// their keys type it.
    @Test func aPointOfTheGraphHasItAsItIsTyped() async throws {
        let worksheet = try await Worksheet().typing(#"["pow",["constant","e"],"x"]"#)
        let point = try await worksheet.changing(
            .insertPoint(
                across: Self.exact("2"), height: Self.exact(#"["exp",2]"#), below: worksheet.lines[0].id))
        #expect(try point.lines[1].expression.read() == Typed.structure(#"["tuple",2,["pow",["constant","e"],2]]"#))
    }
}
