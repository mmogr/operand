import EngineInterface
import ExpressionCore
import Testing

@testable import Worksheet

/// Where an answer holds as it is shown and read.
struct ConditionFormTests {
    private static func form(_ condition: String) throws -> ConditionForm {
        ConditionForm(try Typed.condition(condition))
    }

    @Test(
        arguments: [
            (#"[["ge","b",0]]"#, "Only where b is greater than or equal to 0."),
            (
                #"[["gt",["add",1,"r"],0],["gt",["div","A","P"],0]]"#,
                "Only where 1 plus r is greater than 0 and A over P is greater than 0."
            ),
            (
                #"[["le",["le",["div",["mul",-1,["constant","pi"]],2],"a"],["div",["constant","pi"],2]]]"#,
                "Only where negative pi over 2 is less than or equal to a is less than or equal to pi over 2."
            ),
            (
                #"[["lt","b",1],["lt","c",2],["ne","a",0]]"#,
                "Only where b is less than 1 and c is less than 2 and a is not equal to 0."
            ),
            (#"["a"]"#, "This holds only for some values of a."),
            (#"["a","b"]"#, "This holds only for some values of a and b."),
            (#"["A","P","r"]"#, "This holds only for some values of A, P and r."),
        ])
    func itIsReadInTheWordsForItsRelationsAndNames(condition: String, said: String) throws {
        #expect(try Self.form(condition).spokenForm == said)
    }

    /// A quotient is on one line where a slash reads as its rule does.
    @Test(
        arguments: [
            (#"["div","A","P"]"#, [#""A""#, #""P""#]),
            (#"["div",["mul",-1,["constant","pi"]],2]"#, [#"["mul",-1,["constant","pi"]]"#, "2"]),
            (#"["div",["pow","a",2],4]"#, [#"["pow","a",2]"#, "4"]), (#"["div",["add","a",1],2]"#, []),
            (#"["div","a",["mul",2,"b"]]"#, []), (#"["div",["div","a","b"],2]"#, []),
            (#"["div",["mul",["div","a","b"],"c"],2]"#, []), (#"["div","a",-2]"#, []), (#"["add",1,"r"]"#, []),
        ])
    func aQuotientIsWrittenWithASlashWhereThatReadsTheSame(side: String, slashed: [String]) throws {
        guard case .statements(let statements) = try Self.form(#"[["ne","x",\#(side)]]"#) else {
            Issue.record("it has no statements")
            return
        }
        let shown = statements[0].sides[1]
        #expect(try shown.tree.read() == Typed.tree(side).read())
        let drawn = try (slashed.isEmpty ? [side] : slashed).map { try Typed.tree($0).read() }
        #expect(try shown.drawn.map { try $0.read() } == drawn)
    }

    /// A tree holds an angle on a number alone, so this side has none. To leave the
    /// statement out would say that the answer holds where b is 0.
    @Test func aConditionWithASideThatCannotBeWrittenGivesItsNames() throws {
        let condition = #"[["gt","b",0],["gt",["degrees","a"],0]]"#
        #expect(try Self.form(condition) == .names([Name("b")!, Name("a")!]))
    }

    @Test func aLineWithNoResultOrNoneThatIsShownSaysNothingOfWhereItHolds() throws {
        let request = EngineRequest(operation: .simplify, expression: try Typed.structure(#""x""#), arguments: [])
        #expect(LineState.waiting(request).condition == nil)
        let held = try Typed.condition(#"["a"]"#)
        for (form, isShown) in [(#""x""#, true), (#"["degrees","x"]"#, false)] {
            let result = EngineResult(.init(try Typed.structure(form)), check: .unchecked, onlyWhere: held)
            #expect((LineState.answered(.result(result), for: request).condition != nil) == isShown)
        }
    }
}
