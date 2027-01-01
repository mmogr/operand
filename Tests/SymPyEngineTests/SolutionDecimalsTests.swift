import EngineInterface
import ExpressionCore
import Testing

/// Solutions solve gives, asked for their other form through the real
/// engine: each that is a number and not rational has its decimal.
@Suite(.serialized, .timeLimit(.minutes(5)))
struct SolutionDecimalsTests {
    private static let owner = RequestOwner(1)
    private static let rootTwo = #"["decimal",141421356237309504880168872421,29]"#
    private static let minusRootTwo = #"["decimal",-141421356237309504880168872421,29]"#

    private static func structure(_ expression: String) throws -> Structure {
        try Structure(encoded: Array(#"{"version":1,"expression":\#(expression)}"#.utf8))
    }

    private static func solve(_ equation: String) throws -> EngineRequest {
        EngineRequest(operation: .solve, expression: try structure(equation), arguments: [try structure(#""x""#)])
    }

    /// What solve gives first for `equation`, and its forms.
    private static func forms(
        _ equation: String, in queue: EngineQueue
    ) async throws -> (
        first: EngineResult.Form, all: [EngineResult.Form]
    ) {
        let solved = try await queue.submit(try solve(equation), for: owner).result
        let first = try #require(solved.forms.first)
        // Asked as the reply wrote it, with the number of a family's whole number.
        guard case .forms(let given, _, _) = solved.cases[0].content else { return (first, []) }
        return (first, try await queue.submit(FormsRequest(given[0].expression), for: owner).result.forms)
    }

    @Test func eachSolutionThatIsNotRationalHasItsDecimalAndTheOthersStayAsTheyAre() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        for (equation, decimals) in [
            (#"["eq",["pow","x",2],2]"#, #"["list",["eq","x",\#(Self.minusRootTwo)],["eq","x",\#(Self.rootTwo)]]"#),
            (
                #"["eq",["add",["pow","x",3],["mul",-2,"x"]],0]"#,
                #"["list",["eq","x",\#(Self.minusRootTwo)],["eq","x",0],["eq","x",\#(Self.rootTwo)]]"#
            ),
            (
                #"["eq",["pow","x",2],-2]"#,
                #"["list",["eq","x",["mul",\#(Self.minusRootTwo),["constant","i"]]],"#
                    + #"["eq","x",["mul",\#(Self.rootTwo),["constant","i"]]]]"#
            ),
            (#"["eq",["mul",2,"x"],["constant","pi"]]"#, #"["eq","x",["decimal",157079632679489661923132169164,29]]"#),
        ] {
            let (first, all) = try await Self.forms(equation, in: queue)
            #expect(all == [first, .init(try Self.structure(decimals), isApproximate: true)], "\(equation)")
        }
        // Built again, these roots are written another way: the first form is still the one asked about.
        let (first, all) = try await Self.forms(#"["eq",["pow","x",5],1]"#, in: queue)
        #expect(all.first == first && all.map(\.isApproximate) == [false, true])
    }

    @Test func solutionsThatAreRationalOrHoldALetterHaveNoOtherForm() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        for equation in [
            #"["eq",["pow","x",2],4]"#, #"["eq",["pow","x",2],"a"]"#, #"["eq",["pow","x",2],-1]"#,
            #"["eq",["sin","x"],0]"#,
            // (2 − i)x = 1 + i, which SymPy answers with (1 + i)(2 + i)/5.
            #"["eq",["mul",["add",2,["mul",-1,["constant","i"]]],"x"],["add",1,["constant","i"]]]"#,
        ] {
            let (first, all) = try await Self.forms(equation, in: queue)
            #expect(all == [first], "\(equation)")
        }
    }

    @Test func aRootWithRationalPartsIsExactBesideRootsGivenAsDecimals() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let cubic = #"["add",["pow","x",3],["mul",-3,"x"],1]"#
        let low = #"["eq","x",["decimal",-187938524157181676810821855465,29]]"#
        let middle = #"["eq","x",["decimal",347296355333860697703433253539,30]]"#
        let high = #"["eq","x",["decimal",153208888623795607040478530111,29]]"#
        let unit = #"["constant","i"]"#
        for (factor, roots) in [
            (#"["add","x",-1]"#, #"["list",\#(low),\#(middle),["eq","x",1],\#(high)]"#),
            (
                #"["add",["pow","x",2],1]"#,
                #"["list",\#(low),\#(middle),\#(high),["eq","x",["mul",-1,\#(unit)]],["eq","x",\#(unit)]]"#
            ),
        ] {
            let request = try Self.solve(#"["eq",["mul",\#(factor),\#(cubic)],0]"#)
            let result = try await queue.submit(request, for: Self.owner).result
            #expect(result.forms == [.init(try Self.structure(roots), isApproximate: true)], "\(factor)")
        }
        let quintic = try Self.solve(#"["eq",["add",["pow","x",5],"x"],2]"#)
        let first = try #require(try await queue.submit(quintic, for: Self.owner).result.forms.first)
        guard case .operation(.list, let roots) = first.expression else {
            Issue.record("the roots are not a list")
            return
        }
        #expect(first.isApproximate)
        #expect(roots.first == (try Self.structure(#"["eq","x",1]"#)))
        let exact = try roots.map { root in
            let encoded = try #require(String(bytes: try root.encodedExpression(), encoding: .utf8))
            return !encoded.contains("decimal")
        }
        #expect(exact == [true, false, false, false, false])
    }

    @Test func aNumberWithRationalPartsHasNoFormThatIsMarkedApproximate() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let unit = #"["constant","i"]"#
        for number in [unit, #"["add",1,\#(unit)]"#, #"["div",["mul",["add",1,\#(unit)],["add",2,\#(unit)]],5]"#] {
            let forms = try await queue.submit(FormsRequest(try Self.structure(number)), for: Self.owner).result.forms
            #expect(forms.allSatisfy { !$0.isApproximate }, "\(number)")
        }
    }

    /// A solve of √(x + a) + √(x + b) + √(x + c) = d, cancelled while
    /// Python works on it, leaves the next solutions their decimals.
    @Test func solutionsHaveTheirDecimalsAfterASolveIsCancelled() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let roots = ["a", "b", "c"].map { #"["sqrt",["add","x","\#($0)"]]"# }.joined(separator: ",")
        let slow = try ExamplesAfterCancelTests.Slow(try Self.solve(#"["eq",["add",\#(roots)],"d"]"#))
        _ = try await ExamplesAfterCancelTests.cancel(slow, at: .milliseconds(100), in: queue)
        let (_, all) = try await Self.forms(#"["eq",["pow","x",2],2]"#, in: queue)
        #expect(all.map(\.isApproximate) == [false, true])
    }
}
