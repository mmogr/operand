import EngineInterface
import ExpressionCore
import Operations
import Testing

@testable import Worksheet

/// An answer is shown in its forms, in order: exact first, then its
/// decimal, marked approximate only when it is not the whole of the value.
struct AnswerFormTests {
    static func answered(_ answer: Answer) throws -> LineState {
        .answered(answer, for: EngineRequest(operation: .simplify, expression: try Typed.structure("1"), arguments: []))
    }

    static func maths(_ expression: String) throws -> AnswerForm.Content {
        .maths(try Typed.tree(expression))
    }

    @Test func aThirdIsExactThenApproximateAndAQuarterIsExactThenExact() throws {
        let third = try Self.answered(.number(try Typed.number(#"["div",1,3]"#))).forms
        #expect(third.map(\.content) == [try Self.maths(#"["div",1,3]"#), .text("0.3333333333")])
        #expect(third.map(\.isApproximate) == [false, true])
        let quarter = try Self.answered(.number(try Typed.number(#"["div",1,4]"#))).forms
        #expect(quarter.map(\.content) == [try Self.maths(#"["div",1,4]"#), .text("0.25")])
        #expect(quarter.map(\.isApproximate) == [false, false])
    }

    @Test func aFractionAboveOneEndsWithItsMixedNumber() throws {
        let forms = try Self.answered(.number(try Typed.number(#"["div",-7,2]"#))).forms
        #expect(forms.map(\.content) == [try Self.maths(#"["div",-7,2]"#), .text("-3.5"), .text("-3 1/2")])
        #expect(forms.allSatisfy { !$0.isApproximate })
    }

    @Test func anApproximateNumberFromTheEngineIsRoundedAndMarked() throws {
        let piToThirty = try #require(ExampleForms.approximated)
        let result = EngineResult(EngineResult.Form(piToThirty, isApproximate: true), check: .unchecked)
        let forms = try Self.answered(.result(result)).forms
        #expect(forms == [AnswerForm(content: .text("3.141592654"), isApproximate: true)])
        let half = EngineResult.Form(try Typed.structure(#"["div",1,2]"#), isApproximate: true)
        #expect(
            try Self.answered(.result(EngineResult(half, check: .unchecked))).forms == [
                AnswerForm(content: .text("0.5"), isApproximate: true)
            ])
    }

    /// The decimal of 1 + √2·i: its whole part has no point after it.
    @Test func aComplexNumbersWholePartIsShownWithNoPoint() throws {
        let (one, rootTwo) = (
            #"["decimal",100000000000000000000000000000,29]"#, #"["decimal",141421356237309504880168872421,29]"#
        )
        let value = try Typed.structure(#"["add",\#(one),["mul",\#(rootTwo),["constant","i"]]]"#)
        let state = try Self.answered(
            .result(EngineResult(EngineResult.Form(value, isApproximate: true), check: .unchecked)))
        let shown = try Self.maths(#"["add",1,["mul",["decimal",1414213562,9],["constant","i"]]]"#)
        #expect(state.forms == [AnswerForm(content: shown, isApproximate: true)])
    }

    @Test func theEnginesFormsAreMathsInTheOrderItGaveThem() throws {
        let factors = try Typed.structure(#"["mul",["add","x",-1],["add","x",1]]"#)
        let root = try Typed.structure(#"["sqrt",2]"#)
        let result = EngineResult(
            EngineResult.Form(root), otherForms: [EngineResult.Form(factors, isApproximate: true)], check: .unchecked)
        let state = try Self.answered(.result(result))
        #expect(
            state.forms.map(\.content) == [
                .maths(try Typed.tree(#"["sqrt",2]"#)),
                .maths(
                    try Typed.tree(
                        #"["mul",["add","x",-1],["add","x",1]]"#)),
            ])
        #expect(state.forms.map(\.isApproximate) == [false, true])
        #expect(state.sentence == nil)
    }

    @Test func aListOfRootsIsAListFormOfItsItemsInOrder() throws {
        let roots = try Typed.structure(#"["list",["eq","x",-2],["eq","x",2]]"#)
        let state = try Self.answered(.result(EngineResult(EngineResult.Form(roots), check: .symbolic)))
        #expect(
            state.forms.map(\.content) == [
                .list([try Typed.tree(#"["eq","x",-2]"#), try Typed.tree(#"["eq","x",2]"#)])
            ])
        #expect(state.forms.map(\.isApproximate) == [false])
        #expect(state.sentence == nil)
    }

    /// The real roots of x³ − 3x + 1 = 0, as the engine gives them when it
    /// can write no exact form: decimals of 30 digits, approximate.
    @Test func rootsGivenAsDecimalsAreAnApproximateListEachRoundedToTheDigitsShown() throws {
        let roots = try Typed.structure(
            #"["list",["eq","x",["decimal",-187938524157181676810821855465,29]],"#
                + #"["eq","x",["decimal",347296355333860697703433253539,30]],"#
                + #"["eq","x",["decimal",153208888623795607040478530111,29]]]"#)
        let state = try Self.answered(
            .result(EngineResult(EngineResult.Form(roots, isApproximate: true), check: .numeric)))
        let name = try Typed.tree(#""x""#)
        let rounded = try [
            #"["decimal",-1879385242,9]"#, #"["decimal",3472963553,10]"#, #"["decimal",1532088886,9]"#,
        ].map { AnswerForm.Solution.rounded(name, try Typed.tree($0)) }
        #expect(state.forms == [AnswerForm(content: .solutions(rounded), isApproximate: true)])
    }

    @Test func aFormThatCannotBeWrittenIsLeftOutAndWithNoneTheLineSaysSo() throws {
        // Bars straight around a matrix read as a determinant, so a tree
        // holds no absolute value of one; nor does a list with such an item.
        let list = try Typed.structure(#"["list",1,["abs",["matrix",[1,2]]]]"#)
        let one = try Typed.structure("1")
        let mixed = try Self.answered(
            .result(EngineResult(EngineResult.Form(list), otherForms: [EngineResult.Form(one)], check: .unchecked)))
        #expect(mixed.forms.map(\.content) == [try Self.maths("1")])
        let none = try Self.answered(.result(EngineResult(EngineResult.Form(list), check: .unchecked)))
        #expect(none.forms.isEmpty)
        #expect(none.sentence == "The result cannot be written as maths.")
    }

    @Test func aLineWithNoValueHasNoForms() throws {
        let request = EngineRequest(operation: .simplify, expression: try Typed.structure("1"), arguments: [])
        let states: [LineState] = [
            .empty, .waiting(request), .asTyped, .refused(.tooLarge),
            try Self.answered(.failed(.notDefined)), try Self.answered(.divisionByZero),
            try Self.answered(.tooLarge),
        ]
        #expect(states.allSatisfy { $0.forms.isEmpty })
    }
}

/// The approximate example of the operation table's result.
enum ExampleForms {
    static var approximated: Structure? {
        OperationTable.operations.first { $0.id == .approximate }?.examples.first?.result
    }
}
