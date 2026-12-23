import EngineInterface
import ExpressionCore
import Operations
import TestSupport
import Testing

@testable import Worksheet

/// A line that calls a function follows its definition as it is edited,
/// moved and deleted; what a badge on a call sends; and a saved worksheet
/// that holds calls.
struct FunctionChangeTests {
    @Test func aCallIsWorkedOutAgainWhenTheDefinitionChanges() async throws {
        let worksheet = try await Worksheet().keying("f(x):x^2", "g(x):f(x)+1", "g(2)")
        #expect(FunctionTests.value(of: worksheet.lines[2].state) == (try Typed.number("5")))
        let edited = try await worksheet.changing(.editLine(worksheet.lines[0].id, try Keyed.tree("f(x):x+5")))
        #expect(FunctionTests.value(of: edited.lines[2].state) == (try Typed.number("8")))
        let value = try await worksheet.changing(.editLine(worksheet.lines[0].id, try Keyed.tree("f:7")))
        #expect(FunctionTests.value(of: value.lines[2].state) == (try Typed.number("15")))
        let half = try await worksheet.changing(.editLine(worksheet.lines[0].id, try Keyed.tree("f(x):x+")))
        #expect(half.lines[1].state == (try LineState.refused(.definitionRefused(VariableTests.name("f")))))
    }

    @Test func aCallWhoseDefinitionIsDeletedOrMovedBelowOrInAnotherSectionSaysSo() async throws {
        let worksheet = try await Worksheet().keying("f(x):x^2", "f(3)", "f(3)^2")
        let (section, id) = (worksheet.sections[0].id, worksheet.lines[0].id)
        let deleted = try await worksheet.changing(.removeLine(id))
        for state in deleted.lines.map(\.state) {
            #expect(FunctionTests.unreadable(state) == .nameBeforeBrackets)
            #expect(state.sentence?.contains("define it above") == true)
        }
        let below = try await worksheet.changing(.moveLine(id, section: section, index: 2))
        #expect(below.lines[2].id == id && FunctionTests.unreadable(below.lines[0].state) == .nameBeforeBrackets)
        let back = try await below.changing(.moveLine(id, section: section, index: 0))
        #expect(back.lines.map(\.state) == worksheet.lines.map(\.state))
        let other = try await worksheet.changing(.insertSection(title: "", index: 1)).keying("f(3)")
        #expect(FunctionTests.unreadable(try #require(other.lines.last).state) == .nameBeforeBrackets)
    }

    /// The badge `text` tapped on the run of the last line from `start`.
    static func tapping(_ text: String, on run: Range<Int>, of worksheet: Worksheet) throws -> Worksheet {
        let line = try #require(worksheet.lines.last)
        let selection = Selection(slot: .root, range: run)
        let level = try #require(line.expression.path(from: selection, with: line.names).first)
        let offer = try #require(OperationTable.offers(for: level).first { $0.badge == text })
        return try worksheet.applying(try worksheet.operating(offer, on: selection, in: line.id))
    }

    @Test func aBadgeOnACallAsksTheEngineForWhatTheFunctionGives() async throws {
        let worksheet = try await Worksheet().keying("f(x):x^2>-1", "f(t)+1")
        let made = try Self.tapping("Factor", on: 0..<2, of: worksheet)
        let asked = EngineRequest(
            operation: .factor, expression: try Typed.structure(#"["add",["pow","t",2],-1]"#), arguments: [])
        #expect(made.lines[2].state == .waiting(asked))
        let without = try made.applying(.removeLine(made.lines[0].id))
        #expect(without.lines[1].state == .refused(.functionNotDefined(try VariableTests.name("f"))))
        #expect(
            without.lines[1].state.sentence == "No line above this one in its section defines the function f.")
        let solved = try Self.tapping(
            "Solve for t", on: 0..<4, of: try await Worksheet().keying("f(x):x^2>-1", "f(t)=3"))
        #expect(
            solved.lines[2].state
                == .waiting(
                    EngineRequest(
                        operation: .solve, expression: try Typed.structure(#"["eq",["add",["pow","t",2],-1],3]"#),
                        arguments: [try Typed.structure(#""t""#)])))
    }

    @Test func aCallInAnIntegralAndInAnEquationAsksWhatTheRealEngineIsHeldTo() async throws {
        let integral = try await Worksheet().keying("f(x):x^2>+1", "#0>1>f(t)>t")
        #expect(integral.lines[1].state == .waiting(try CallExample.integral().request))
        let equation = try Self.tapping(
            "Solve for x", on: 0..<4, of: try await Worksheet().keying("f(x):x^2>+1", "f(x)=5"))
        #expect(equation.lines[2].state == .waiting(try CallExample.equation().request))
    }

    @Test func aFunctionIsListedAmongTheNamesWithItsParametersAndWhatItIs() async throws {
        let worksheet = try await Worksheet().keying("f(x):x^2", "a:f(3)", "g(x,y):f(x)+y")
        let names = worksheet.variables[0].names
        #expect(names.map(\.name.text) == ["f", "a", "g"])
        #expect(names.map { $0.parameters.map(\.text) } == [["x"], [], ["x", "y"]])
        #expect(names[0].value == (try VariablesTests.maths(#"["pow","x",2]"#)))
        #expect(names[1].value == (try VariablesTests.maths("9")))
        #expect(names[2].value == (try VariablesTests.maths(#"["add",["f","x"],"y"]"#)))
    }

    @Test func aSavedWorksheetReadsItsCallsAgainWithTheirAnswers() async throws {
        let worksheet = try await Worksheet().keying("f(x):√x", "f(t)", "a:3", "a(4)")
        guard case .waiting(let request) = worksheet.lines[1].state else {
            Issue.record("the call asks nothing")
            return
        }
        let root = EngineResult(EngineResult.Form(try Typed.structure(#"["sqrt","t"]"#)), check: .unchecked)
        let answered = worksheet.answering(worksheet.lines[1].id, request, with: .result(root))
        let read = try Worksheet(saved: try answered.saved())
        #expect(await Settling.natively(read) == answered)
        #expect(read.lines[1].state == .answered(.result(root), for: request))
        #expect(FunctionTests.value(of: answered.lines[3].state) == (try Typed.number("12")))
    }

    /// A worksheet with the one line `x(x + 1)²`, saved when it was read as
    /// a product, with the answer it then had.
    static let savedAsAProduct =
        #"{"version":2,"next":3,"sections":[{"id":1,"title":"","lines":[{"id":2,"tree":{"version":1,"root":["#
        + #"{"id":1,"kind":"name","name":"x"},{"id":6,"kind":"power","base":[{"id":2,"kind":"brackets","contents":["#
        + #"{"id":3,"kind":"name","name":"x"},{"id":4,"kind":"plus"},{"id":5,"kind":"digit","digit":1}]}],"#
        + #""exponent":[{"id":7,"kind":"digit","digit":2}]}]},"answer":{"asked":["mul","x",["pow",["add","x",1],2]],"#
        + #""forms":[{"expression":["mul","x",["pow",["add","x",1],2]],"approximate":false}],"#
        + #""checked":"symbolically"}}]}]}"#

    @Test func aSavedLineOnceReadAsAProductOpensAsTypedAndSaysWhyItIsRefused() async throws {
        let read = try Worksheet(saved: Array(Self.savedAsAProduct.utf8))
        let line = try #require(read.lines.first)
        #expect(line.expression == (try Keyed.tree("x(x+1)^2")))
        #expect(FunctionTests.unreadable(line.state) == .nameBeforeBrackets)
        #expect(line.state.unreadablePart == Selection(slot: .root, range: 1..<2))
        #expect(line.state.sentence?.contains("Put × between them, or define it above") == true)
        #expect(line.state.forms.isEmpty)
        // It is saved again as it was typed, and reads once x is defined.
        let again = try Worksheet(saved: try read.saved())
        #expect(again.lines.map(\.expression) == [line.expression])
        let defined = try await again.changing(
            .insertLine(try Keyed.tree("x:2"), origin: nil, section: again.sections[0].id, index: 0))
        #expect(FunctionTests.value(of: defined.lines[1].state) == (try Typed.number("18")))
    }

    @Test func deletingAFunctionNeverMakesARefusedLineAProduct() async throws {
        for typed in ["f(2)^2", "f(2)!^2", "f(2)^2^3", "f(2)!", "f(2)!^2^3"] {
            let worksheet = try await Worksheet().keying("f(x):x+1", typed)
            let deleted = try await worksheet.changing(.removeLine(worksheet.lines[0].id))
            #expect(FunctionTests.unreadable(deleted.lines[0].state) == .nameBeforeBrackets, "\(typed)")
            let inside = try await Worksheet().keying("f(x):x+1", "g(f):" + typed)
            #expect(FunctionTests.unreadable(inside.lines[1].state) == .variableSpeltAsAFunction, "\(typed)")
        }
    }

    /// The line of `savedAsAProduct` with its power's base as another form
    /// once read as a product: `x((x + 1)!)²` as typed, and `x(x + 1)²` as
    /// the app wrote it, with no brackets in the base.
    @Test func aSavedPowerThatDrawsBracketsFirstOpensAsTypedAndIsRefused() async throws {
        let inner =
            #"{"id":3,"kind":"name","name":"x"},{"id":4,"kind":"plus"},{"id":5,"kind":"digit","digit":1}"#
        let typed = #"{"id":2,"kind":"brackets","contents":[\#(inner)]}"#
        let sum = #"["add","x",1]"#
        for (base, asked, count) in [
            (typed + #",{"id":8,"kind":"factorial"}"#, #"["factorial",\#(sum)]"#, 2), (inner, sum, 3),
        ] {
            let saved = Self.savedAsAProduct.replacing(typed, with: base)
                .replacing(sum, with: asked)
            let read = try Worksheet(saved: Array(saved.utf8))
            let line = try #require(read.lines.first)
            guard case .power(let slot, _) = line.expression.root.nodes[1].kind else {
                Issue.record("the line holds no power")
                continue
            }
            #expect(slot.nodes.count == count)
            #expect(FunctionTests.unreadable(line.state) == .nameBeforeBrackets)
            #expect(line.state.unreadablePart == Selection(slot: .root, range: 1..<2))
            #expect(try Worksheet(saved: try read.saved()).lines.map(\.expression) == [line.expression])
            let defined = try await read.changing(
                .insertLine(try Keyed.tree("x:2"), origin: nil, section: read.sections[0].id, index: 0))
            if case .refused = defined.lines[1].state { Issue.record("refused below x := 2: \(asked)") }
        }
    }
}
