import ExpressionCore
import Testing

@testable import EngineInterface

/// The decimals of an answer of several cases or unknowns: which numbers are asked for,
/// and where what comes back goes.
struct AnswerDecimalsTests {
    private static let root = #"["sqrt",2]"#
    private static let ofTheRoot = #"["decimal",1414213562,9]"#
    private static let third = #"["div",["constant","pi"],3]"#
    private static let ofTheThird = #"["decimal",1047197551,9]"#

    private static func structure(_ text: String) throws -> Structure {
        try Structure.decodeExpression(in: Array(text.utf8), at: 0, ofAnAnswer: true).structure
    }

    private static func result(_ forms: String, where condition: String? = nil) throws -> EngineResult {
        let held = try condition.map { try EngineResult.Condition.decode(in: Array($0.utf8), at: 0).condition }
        return try #require(
            EngineResult(
                cases: [.init(.forms([.init(try structure(forms))], .symbolic, []), where: held)], isWhole: held == nil)
        )
    }

    /// What the engine gives for what is asked: itself, and then with the decimals.
    private static func reply(_ asked: FormsRequest, _ decimals: [String]) throws -> EngineResult {
        let items = decimals.map { #"["eq","x",\#($0)]"# }
        let form = try structure(items.count == 1 ? items[0] : #"["list",\#(items.joined(separator: ","))]"#)
        return EngineResult(
            .init(asked.expression), otherForms: [.init(form, isApproximate: true)], check: .unchecked)
    }

    /// Each number of an answer once, wherever it stands, and none with a letter in it.
    @Test func everyNumberIsAskedForOnceAndTurnsWhereverItStands() throws {
        let answers = [
            // Of a pair, twice, beside a whole number and one with a letter.
            (
                #"["list",["system",["eq","x",ROOT],["eq","y",THIRD]],["system",["eq","x",2],["eq","y",ROOT]]]"#,
                [Self.root, Self.third]
            ),
            (#"["system",["eq","x",["mul","a",KEPT]],["eq","y",ROOT]]"#, [Self.root]),
            // The ends of a stretch.
            (#"["list",["lt",["lt",ROOT,"x"],THIRD],["gt","x",3]]"#, [Self.root, Self.third]),
            // An entry of a matrix, beside a number left free, and one the solution is held to.
            (#"["eq","X",["matrix",[ROOT],[["free",1]]]]"#, [Self.root]),
            (#"["where",["system",["eq","x",ROOT],["eq","y",["free",1]]],["le",["free",1],KEPT]]"#, [Self.root]),
        ]
        func written(_ form: String, _ root: String, _ third: String) throws -> Structure {
            try Self.structure(
                form.replacing("ROOT", with: root).replacing("THIRD", with: third).replacing("KEPT", with: Self.root))
        }
        for (form, numbers) in answers {
            let result = try #require(
                EngineResult(cases: [
                    .init(.forms([.init(try written(form, Self.root, Self.third))], .symbolic, []))
                ]))
            let asked = try #require(result.decimalsToAsk)
            let items = numbers.map { #"["eq","x",\#($0)]"# }
            #expect(
                try asked.expression
                    == Self.structure(items.count == 1 ? items[0] : #"["list",\#(items.joined(separator: ","))]"#))
            let decimals = numbers.map { $0 == Self.root ? Self.ofTheRoot : Self.ofTheThird }
            let turned = try #require(result.taking(formsOf: Self.reply(asked, decimals)))
            guard case .forms(let forms, .symbolic, _) = turned.cases[0].content else {
                Issue.record("\(form)")
                continue
            }
            #expect(forms.count == 2 && forms[1].isApproximate && !forms[0].isApproximate)
            #expect(try forms[1].expression == written(form, Self.ofTheRoot, Self.ofTheThird))
            // It is asked for once, and is an answer still, as a file that holds it says.
            #expect(turned.decimalsToAsk == nil && EngineResult(cases: turned.cases) == turned)
        }
    }

    @Test func eachCaseHasTheDecimalsOfItsOwnAndWhereItHoldsIsAsItWas() throws {
        let one = try Self.result(#"["eq","x",["sqrt",2]]"#, where: #"[["ne","a",["sqrt",2]]]"#).cases[0]
        let two = try Self.result(#"["eq","x","b"]"#, where: #"[["eq","a",["sqrt",2]]]"#).cases[0]
        let result = try #require(EngineResult(cases: [one, two]))
        let asked = try #require(result.decimalsToAsk)
        let turned = try #require(result.taking(formsOf: Self.reply(asked, [Self.ofTheRoot])))
        #expect(turned.cases[1] == two && turned.cases[0].condition == one.condition)
        #expect(turned.isWhole && turned.cases[0] != one)
    }

    /// Nothing is asked of an answer with no number to round, and a reply to anything else
    /// is set aside; one with no other form leaves the answer as it was.
    @Test func nothingIsAskedOrTakenWhereThereIsNone() throws {
        #expect(try Self.result(#"["system",["eq","x",1],["eq","y","a"]]"#).decimalsToAsk == nil)
        #expect(try Self.result(#"["eq","x",["sqrt",2]]"#).decimalsToAsk == nil)
        let result = try Self.result(#"["system",["eq","x",["sqrt",2]],["eq","y",1]]"#)
        let other = FormsRequest(try Self.structure(#"["eq","x",["sqrt",3]]"#))
        #expect(try result.taking(formsOf: Self.reply(other, [Self.ofTheRoot])) == nil)
        let asked = try #require(result.decimalsToAsk)
        #expect(result.taking(formsOf: EngineResult(.init(asked.expression), check: .unchecked)) == result)
        #expect(try result.taking(formsOf: Self.reply(asked, [Self.ofTheRoot, Self.ofTheThird])) == nil)
    }
}
