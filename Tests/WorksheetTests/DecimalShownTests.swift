import EngineInterface
import ExpressionCore
import Testing

@testable import Worksheet

/// A number that is as simple as it can be, as √2, asks for its decimal with no tap
/// and shows it, and stays exact where it is used.
@Suite(.timeLimit(.minutes(1)))
struct DecimalShownTests {
    private static let root = #"["sqrt",2]"#

    /// The worksheet with its line `index`, which waits, answered with what it asked
    /// about, and then given the forms after it that `others` spells.
    private static func repeating(
        _ worksheet: Worksheet, _ index: Int = 0, others: [(String, Bool)] = []
    ) throws -> Worksheet {
        let line = worksheet.lines[index]
        guard case .waiting(let request) = line.state else { throw AnswerRepetitionError.notWaiting }
        let form = EngineResult.Form(request.expression)
        let answered = worksheet.answering(
            line.id, request, with: .result(EngineResult(form, check: .unchecked)))
        guard !others.isEmpty else { return answered }
        let found = EngineResult(
            form, otherForms: try others.map { EngineResult.Form(try Typed.structure($0.0), isApproximate: $0.1) },
            check: .unchecked)
        return answered.takingForms(line.id, of: request, found)
    }

    private static let decimal = (#"["decimal",141421356237309504880168872421,29]"#, true)

    @Test func aNumberAsSimpleAsItCanBeAsksForItsDecimalAndIsShownAsThat() async throws {
        for typed in [Self.root, #"["define","a",\#(Self.root)]"#] {
            let answered = try Self.repeating(try await Worksheet().typing(typed))
            #expect(answered.lines[0].answerRepeatsTheLine)
            #expect(answered.lines[0].decimalToAsk == FormsRequest(try Typed.structure(Self.root)))
            let taken = try Self.repeating(try await Worksheet().typing(typed), others: [Self.decimal])
            let line = taken.lines[0]
            #expect(!line.answerRepeatsTheLine && line.decimalToAsk == nil)
            let shown = AnswerForm(content: .text("1.414213562"), isApproximate: true)
            var forms = ShownForms()
            #expect(forms.form(of: line) == shown)
            forms.turn(line)
            #expect(forms.form(of: line) == shown, "√2 is drawn beside √2")
        }
    }

    /// π and e are their own values, and are worked out for the decimal alone.
    @Test func piAndEAskForTheirDecimalsAndIAndInfinityAreShownAsTyped() async throws {
        for name in ["pi", "e"] {
            let answered = try Self.repeating(try await Worksheet().typing(#"["constant","\#(name)"]"#))
            #expect(answered.lines[0].decimalToAsk != nil, "\(name)")
        }
        let others = try await Worksheet().typing(#"["constant","i"]"#, #"["constant","infinity"]"#)
        #expect(others.lines.allSatisfy { $0.state == .asTyped && $0.decimalToAsk == nil })
    }

    @Test func aNameDefinedAsTheRootOfTwoIsThatExactlyWhereItIsUsed() async throws {
        let typed = try await Worksheet().typing(#"["define","a",\#(Self.root)]"#, #"["pow","a",2]"#)
        let taken = try Self.repeating(typed, others: [Self.decimal])
        #expect(
            taken.lines[1].state
                == .waiting(
                    EngineRequest(
                        operation: .simplify, expression: try Typed.structure(#"["pow",\#(Self.root),2]"#),
                        arguments: [])))
        let value = taken.variables()[0].names[0].value
        #expect(value == AnswerForm(content: .maths(try Typed.tree(Self.root)), isApproximate: false))
    }

    @Test func aLineWithANameAndANumberTheNativeArithmeticGivesAskForNoDecimal() async throws {
        let named = #"["mul",["sqrt",2],"x"]"#
        let line = try Self.repeating(try await Worksheet().typing(named)).lines[0]
        #expect(line.answerRepeatsTheLine && line.decimalToAsk == nil)
        let numbers = try await Worksheet().typing("7", #"["div",1,3]"#, #"["decimal",25,1]"#)
        #expect(numbers.lines.allSatisfy { $0.decimalToAsk == nil })
        // √8 is answered as 2√2, which is drawn, and turns to its decimal at a tap.
        let worksheet = try await Worksheet().typing(#"["sqrt",8]"#)
        guard case .waiting(let request) = worksheet.lines[0].state else { throw AnswerRepetitionError.notWaiting }
        let result = EngineResult(
            EngineResult.Form(try Typed.structure(#"["mul",2,["sqrt",2]]"#)), check: .unchecked)
        let other = worksheet.answering(worksheet.lines[0].id, request, with: .result(result)).lines[0]
        #expect(other.decimalToAsk == nil && other.state.formsToAsk != nil)
    }
}
