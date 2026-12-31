import EngineInterface
import ExpressionCore
import Testing

/// A decimal from the real engine has no digit in it that is not right, and
/// a number that is not told from 0 is never said to be about 0.
@Suite(.serialized, .timeLimit(.minutes(5)))
struct DecimalTests {
    private static let owner = RequestOwner(1)
    private static let small = #"["add",["cosh",["decimal",4005,1]],["mul",-1,["sinh",["decimal",4005,1]]]]"#
    private static let smaller = #"["add",["cosh",4005],["mul",-1,["sinh",4005]]]"#
    private static let nothing =
        #"["add",["pow",["sin",["decimal",13,1]],2],["pow",["cos",["decimal",13,1]],2],-1]"#

    private static func structure(_ expression: String) throws -> Structure {
        try Structure(encoded: Array(#"{"version":1,"expression":\#(expression)}"#.utf8))
    }

    private static func approximate(_ expression: String) throws -> EngineRequest {
        EngineRequest(
            operation: .approximate, expression: try structure(expression), arguments: [try structure("10")])
    }

    /// ∫₀¹ e^(cos x) dx, and a line with ∫₀¹ √x·cos(x²) dx in it, which has a
    /// form the app cannot write, against their values worked out apart from
    /// the engine. Over a pole there is no value to round.
    @Test func aDefiniteIntegralWithNoExactFormIsGivenAsItsDecimal() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let waves = #"["exp",["cos","x"]]"#
        let root = #"["mul",["sqrt","x"],["cos",["pow","x",2]]]"#
        for (line, shown) in [
            (#"["integral",\#(waves),"x",0,1]"#, "2.341574842"),
            (#"["add",1,["integral",\#(root),"x",0,1]]"#, "1.580042065"),
        ] {
            let asked = EngineRequest(operation: .simplify, expression: try Self.structure(line), arguments: [])
            let result = try await queue.submit(asked, for: Self.owner).result
            #expect(result.forms.count == 1 && result.forms[0].isApproximate && result.check == .numeric, "\(line)")
            #expect(DecimalForm(try result.forms[0].expression.exactValue()).number == shown, "\(line)")
        }
        let pole = #"["integral",["div",\#(root),["add","x",["mul",-1,["div",1,2]]]],"x",0,1]"#
        let asked = EngineRequest(operation: .simplify, expression: try Self.structure(pole), arguments: [])
        await #expect(throws: EngineError.self) { try await queue.submit(asked, for: Self.owner).result }
    }

    @Test func aDecimalHasTheDigitsOfANumberWhoseTermsCancelAndAnExactZeroWhereItIsShownToBeZero() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let unit = #"["constant","i"]"#
        for (expression, found, isApproximate) in [
            // cosh 400.5 − sinh 400.5 is e^(−400.5): SymPy's 30 digits of it
            // are what rounding left of terms the same for 174 digits.
            (Self.small, #"["decimal",116160907895652397521834638143,203]"#, true),
            // SymPy gives ln(1 + 10⁻⁵⁰) as 0.
            (#"["ln",["add",1,["decimal",1,50]]]"#, #"["decimal",100000000000000000000000000000,79]"#, true),
            // SymPy gives tanh(cosh 600 − sinh 600), which is 10⁻²⁶¹, as −1:
            // what rounding left of the two terms, and tanh of that.
            (
                #"["tanh",["add",["cosh",600],["mul",-1,["sinh",600]]]]"#,
                #"["decimal",265039655300431081633867944727,290]"#, true
            ),
            // sin² 1.3 + cos² 1.3 − 1 is shown to be 0.
            (Self.nothing, "0", false),
            // A real number, to which SymPy gives an imaginary part of what
            // rounding left.
            (
                #"["add",["pow",["add",1,\#(unit)],["div",1,3]],["pow",["add",1,["mul",-1,\#(unit)]],["div",1,3]]]"#,
                #"["decimal",216843016298270236375933201652,29]"#, true
            ),
        ] {
            let result = try await queue.submit(try Self.approximate(expression), for: Self.owner).result
            #expect(
                result.forms == [EngineResult.Form(try Self.structure(found), isApproximate: isApproximate)],
                "\(expression)")
        }
        // e^(−4005) is not told from 0, and is not said to be about 0. And
        // SymPy's own two workings of the product of 1 + 1/2ⁿ agree on
        // digits that are wrong from the eighth.
        let product = #"["product",["add",1,["div",1,["pow",2,"n"]]],"n",0,["constant","infinity"]]"#
        for expression in [Self.smaller, product] {
            await #expect(throws: EngineError.failed(.couldNotDoThis), "\(expression)") {
                try await queue.submit(try Self.approximate(expression), for: Self.owner).result
            }
        }
    }

    /// ln(2^100000) and sin(4000!) hold whole numbers of 30,103 and 12,674
    /// digits, more than the interpreter turns into text.
    @Test func aNumberThatHoldsAWholeNumberTooLongForTextHasItsDecimal() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        for (expression, found) in [
            (#"["ln",["pow",2,100000]]"#, #"["decimal",693147180559945309417232121458,25]"#),
            (#"["sin",["factorial",4000]]"#, #"["decimal",-912713978032350401089673620462,30]"#),
        ] {
            let result = try await queue.submit(try Self.approximate(expression), for: Self.owner).result
            let form = EngineResult.Form(try Self.structure(found), isApproximate: true)
            #expect(result.forms == [form], "\(expression)")
        }
    }

    @Test func aDecimalRootKeepsAnImaginaryPartThatIsSmall() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        // x² − 2x + 1 + 2·10⁻¹⁰⁰ has the roots 1 ± √2·10⁻⁵⁰i, and the roots of
        // x³ − 3x + 1 are given as decimals, so those are too.
        let equation =
            #"["eq",["mul",["add",["pow","x",2],["mul",-2,"x"],1,["decimal",2,100]],"#
            + #"["add",["pow","x",3],["mul",-3,"x"],1]],0]"#
        let request = EngineRequest(
            operation: .solve, expression: try Self.structure(equation), arguments: [try Self.structure(#""x""#)])
        let result = try await queue.submit(request, for: Self.owner).result
        let one = #"["decimal",100000000000000000000000000000,29]"#
        let small = "141421356237309504880168872421,79"
        let roots = try Self.structure(
            #"["list",["eq","x",["decimal",-187938524157181676810821855465,29]],"#
                + #"["eq","x",["decimal",347296355333860697703433253539,30]],"#
                + #"["eq","x",["decimal",153208888623795607040478530111,29]],"#
                + #"["eq","x",["add",\#(one),["mul",["decimal",-\#(small)],["constant","i"]]]],"#
                + #"["eq","x",["add",\#(one),["mul",["decimal",\#(small)],["constant","i"]]]]]"#)
        #expect(result.forms == [EngineResult.Form(roots, isApproximate: true)])
    }
}
