import EngineInterface
import ExpressionCore
import TestSupport
import Testing

/// Every worked example of the operation table, run through the real
/// engine, SymPy in the embedded CPython, in the app on a simulator, gives
/// the result the table writes, form for form, checked as the table says
/// (ADR 0002). An example the engine answers with a sentence instead, as
/// one it cannot do, is skipped as unsupported rather than failed, and the
/// count of operations with such an example is attached to the test's
/// result: the reading ADR 0002's kill criterion names. An example that
/// gives any other result fails. Solve's and the templates' edges are run
/// the same way.
@Suite(.serialized, .timeLimit(.minutes(5)))
struct OperationExampleTests {
    private static let owner = RequestOwner(1)

    private static func structure(_ expression: String) throws -> Structure {
        try Structure(encoded: Array(#"{"version":1,"expression":\#(expression)}"#.utf8))
    }

    private static func solve(_ equation: String) throws -> EngineRequest {
        EngineRequest(operation: .solve, expression: try structure(equation), arguments: [try structure(#""x""#)])
    }

    @Test func everyExampleOfTheTableGivesItsResultThroughTheRealEngine() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let examples = ExampleRequest.all
        var unsupported: Set<String> = []
        for example in examples {
            do throws(EngineError) {
                let result = try await queue.submit(example.request, for: Self.owner).result
                #expect(result == example.result, "\(example.name)")
            } catch .failed {
                unsupported.insert("\(example.request.operation)")
            } catch {
                Issue.record("\(example.name): \(error)")
            }
        }
        let operations = Set(examples.map { "\($0.request.operation)" })
        // The reading, kept in the test's result bundle as an attachment.
        let reading =
            "\(unsupported.count) of \(operations.count) operations skipped as unsupported"
            + (unsupported.isEmpty ? "" : ": " + unsupported.sorted().joined(separator: ", "))
        Attachment.record(reading, named: "skipped-as-unsupported.txt")
        #expect(operations.count == 18)
    }

    @Test func anOddRootOfANameIsItsRealRoot() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        for (equation, root) in [(#"["eq",["root","x",3],-2]"#, "-8"), (#"["eq",["root","x",3],2]"#, "8")] {
            let result = try await queue.submit(try Self.solve(equation), for: Self.owner).result
            #expect(result.forms.first?.expression == (try Self.structure(#"["eq","x",\#(root)]"#)), "\(equation)")
        }
    }

    @Test func simplifyingJoinsNoOddRootWithAPowerThatWouldBeReadOtherwise() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let (third, sixth, above) = (#"["root","a",3]"#, #"["root","a",6]"#, #"["add",["pow","a",2],1]"#)
        // SymPy has √a for the first, which the line is not where a is below 0, and a^(2/3) for the fourth.
        let lines = [
            (#"["mul",\#(third),\#(sixth)]"#, #"["mul",\#(sixth),\#(third)]"#),
            (#"["pow",["sqrt","a"],["div",2,3]]"#, #"["pow",["sqrt","a"],["div",2,3]]"#),
            (#"["div",["sqrt","a"],\#(third)]"#, #"["div",["sqrt","a"],\#(third)]"#),
            (#"["mul",["sqrt","a"],\#(sixth)]"#, #"["pow",\#(sixth),4]"#),
            (#"["add",["mul",\#(third),\#(sixth)],"a","a"]"#, #"["add",["mul",\#(sixth),\#(third)],["mul",2,"a"]]"#),
            // Each of these reads the same once its powers are joined, and is as it was.
            (#"["mul",["sqrt","a"],["sqrt","a"]]"#, #""a""#), (#"["mul",\#(third),\#(third),\#(third)]"#, #""a""#),
            (#"["mul",\#(third),["root","a",5]]"#, #"["pow","a",["div",8,15]]"#),
            (#"["root",["sqrt","a"],3]"#, sixth),
            (#"["mul",["root",\#(above),3],["root",\#(above),6]]"#, #"["sqrt",\#(above)]"#),
        ]
        for (line, simplified) in lines {
            let request = EngineRequest(operation: .simplify, expression: try Self.structure(line), arguments: [])
            let result = try await queue.submit(request, for: Self.owner).result
            #expect(result.forms.first?.expression == (try Self.structure(simplified)), "\(line)")
        }
    }

    @Test func aRootWithAFractionTakenAwayIsDrawnWithTheMinusBeforeTheFraction() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let line = try Self.structure(#"["eq",["add",["mul",2,"x"],["mul",3,"y"]],1]"#)
        let request = EngineRequest(operation: .solve, expression: line, arguments: [try Self.structure(#""y""#)])
        let form = try #require(try await queue.submit(request, for: Self.owner).result.forms.first).expression
        #expect(form == (try Self.structure(#"["eq","y",["add",["div",1,3],["div",["mul",-2,"x"],3]]]"#)))
        // y = 1/3 − 2x/3, and not 1/3 + (−2x)/3.
        let drawn = try ExpressionTree(writing: form, ids: IdentitySource()).read()
        let term = #"["mul",-1,["div",["mul",2,"x"],3]]"#
        #expect(drawn == (try Self.structure(#"["eq","y",["add",["div",1,3],\#(term)]]"#)))
    }

    @Test func anEquationWithSeveralRootsGivesThemAllAsAListAndOneWithNoneSaysSo() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let roots = try await queue.submit(try Self.solve(#"["eq",["pow","x",2],4]"#), for: Self.owner).result
        #expect(roots.forms.first?.expression == (try Self.structure(#"["list",["eq","x",-2],["eq","x",2]]"#)))
        #expect(roots.check == .symbolic)
        // As typed, x²/x has no value at 0, where SymPy cancels it. √(x²) = x
        // is false of −1, where SymPy says every number.
        for (equation, sentence) in [
            (#"["eq",["abs","x"],-1]"#, Sentence.noSolution), (#"["eq","x","x"]"#, .everyNumber),
            (#"["eq",["div",["pow","x",2],"x"],0]"#, .noSolution), (#"["eq",["tan","x"],["tan","x"]]"#, .cannotSolve),
            (#"["eq",["sqrt",["pow","x",2]],"x"]"#, .cannotSolve),
        ] {
            await #expect(throws: EngineError.failed(sentence), "\(equation)") {
                try await queue.submit(try Self.solve(equation), for: Self.owner).result
            }
        }
    }

    @Test func anEquationTrueWhereverItHasAValueNamesTheNumbersItLeavesOut() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let result = try await queue.submit(try Self.solve(#"["eq",["div","x","x"],1]"#), for: Self.owner).result
        let zero = EngineResult.Form(try Self.structure(#"["eq","x",0]"#))
        #expect(result == EngineResult(zero, check: .symbolic, remark: [.everyNumberExcept]))
    }

    @Test func anEquationWithNoFiniteListOverTheComplexNumbersGivesItsRealRootsAndSaysSo() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        for (equation, roots) in [
            (#"["eq",["abs","x"],2]"#, #"["list",["eq","x",-2],["eq","x",2]]"#),
            (#"["eq",["pow",2,"x"],8]"#, #"["eq","x",3]"#),
        ] {
            let result = try await queue.submit(try Self.solve(equation), for: Self.owner).result
            let form = EngineResult.Form(try Self.structure(roots))
            #expect(result == EngineResult(form, check: .symbolic, remark: [.realSolutionsOnly]), "\(equation)")
        }
        await #expect(throws: EngineError.failed(.noRealSolution)) {
            try await queue.submit(try Self.solve(#"["eq",["pow",["constant","e"],"x"],-1]"#), for: Self.owner).result
        }
    }

    /// x³ − 3x + 1 = 0 has three real roots, which SymPy writes with the
    /// real and imaginary parts of cube roots of complex numbers: they come
    /// as decimals, approximate, each checked at points.
    @Test func rootsWithNoExactFormToWriteComeAsDecimalsCheckedNumerically() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let request = try Self.solve(#"["eq",["add",["pow","x",3],["mul",-3,"x"],1],0]"#)
        let result = try await queue.submit(request, for: Self.owner).result
        let roots = try Self.structure(
            #"["list",["eq","x",["decimal",-187938524157181676810821855465,29]],"#
                + #"["eq","x",["decimal",347296355333860697703433253539,30]],"#
                + #"["eq","x",["decimal",153208888623795607040478530111,29]]]"#)
        #expect(result.forms == [EngineResult.Form(roots, isApproximate: true)])
        #expect(result.check == .numeric)
    }

    /// What goes in place of a name goes there once, though it holds the
    /// name itself, and a name in it is not taken for one a template binds:
    /// the sum of kx for k from 1 to n, with k + 1 in place of x, keeps the
    /// two apart.
    @Test func whatGoesInPlaceOfANameGoesThereOnceAndIsNotBoundByATemplate() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        for (expression, replacement, result) in [
            (#"["add",["pow","x",2],["mul",3,"x"]]"#, #"["add","x",1]"#, #"["add",["pow","x",2],["mul",5,"x"],4]"#),
            (#"["sum",["mul","k","x"],"k",1,3]"#, #"["add","k",1]"#, #"["add",["mul",6,"k"],6]"#),
            (#"["integral",["mul","t","x"],"t",0,2]"#, #""t""#, #"["mul",2,"t"]"#),
        ] {
            let substitute = EngineRequest(
                operation: .substitute, expression: try Self.structure(expression),
                arguments: [try Self.structure(#""x""#), try Self.structure(replacement)])
            let given = try await queue.submit(substitute, for: Self.owner).result
            let expanded = EngineRequest(
                operation: .expand, expression: try #require(given.forms.first).expression, arguments: [])
            #expect(
                try await queue.submit(expanded, for: Self.owner).result.forms.first?.expression
                    == (try Self.structure(result)), "\(expression)")
        }
    }

    @Test func aTemplateWithNoValueSaysWhyAndASeriesAboutAPoleIsALaurentSeries() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let infinity = #"["constant","infinity"]"#
        for (expression, sentence) in [
            (#"["integral",["div",1,"x"],"x",1,\#(infinity)]"#, Sentence.doesNotConverge),
            (#"["integral",["pow","x","x"],"x"]"#, .noAntiderivative),
            (#"["limit",["div",["abs","x"],"x"],"x",0]"#, .limitDoesNotExist),
            (#"["sum",["div",1,"k"],"k",1,\#(infinity)]"#, .doesNotConverge),
        ] {
            let request = EngineRequest(operation: .simplify, expression: try Self.structure(expression), arguments: [])
            await #expect(throws: EngineError.failed(sentence), "\(expression)") {
                try await queue.submit(request, for: Self.owner).result
            }
        }
        let series = EngineRequest(
            operation: .series, expression: try Self.structure(#"["div",1,["sin","x"]]"#),
            arguments: [try Self.structure(#""x""#), try Self.structure("3")])
        let laurent = try Self.structure(#"["add",["div",["mul",7,["pow","x",3]],360],["div","x",6],["div",1,"x"]]"#)
        #expect(try await queue.submit(series, for: Self.owner).result.forms.first?.expression == laurent)
        // From the right of 0 alone, the series of |x| would be x.
        let absolute = EngineRequest(
            operation: .series, expression: try Self.structure(#"["abs","x"]"#),
            arguments: [try Self.structure(#""x""#), try Self.structure("3")])
        await #expect(throws: EngineError.failed(.noSeries)) {
            try await queue.submit(absolute, for: Self.owner).result
        }
    }

    @Test func everyRequestForOtherFormsGivesItsFormsThroughTheRealEngine() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        for example in try FormsExample.all {
            #expect(
                try await queue.submit(example.request, for: Self.owner).result == example.result, "\(example.name)")
        }
    }

    /// Factoring the expanded form of a sum of six names to the eighth
    /// power, 1,287 terms, takes seconds: a cancel stops it, and the engine
    /// takes the next request.
    @Test func aRequestForOtherFormsThatIsCancelledStopsAndTheEngineTakesTheNext() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let power = Structure.operation(.pow, [EngineContractTests.sum, .whole(WholeNumber(digits: "8")!)])
        let expanded = try await queue.submit(
            EngineRequest(operation: .expand, expression: power, arguments: []), for: Self.owner
        ).result
        let slow = FormsRequest(try #require(expanded.forms.first).expression)
        let asked = await queue.submit(slow, for: Self.owner)
        let seven = FormsRequest(try Self.structure("7"))
        let after = await queue.submit(seven, for: RequestOwner(2))
        asked.cancel()
        await #expect(throws: EngineError.cancelled) { try await asked.result }
        let next = try await after.result
        #expect(next == EngineResult(EngineResult.Form(try Self.structure("7")), check: .unchecked))
    }

    /// Each takes SymPy longer than 20 seconds on a Mac, the first as it is
    /// asked for the sign at a root over the real numbers and the others as
    /// it looks for roots over the complex ones: a cancel stops each, once it
    /// is under way, and the engine takes the next request, in less than 5
    /// seconds of the processor's time.
    @Test func aSolveThatTakesLongIsStoppedByACancelAndTheEngineTakesTheNext() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        for equation in [
            #"["eq",["add",["pow","x",2],"x",["sqrt",2]],["div","x",["abs",["add","x",-1]]]]"#,
            #"["eq",["add",["root","x",3],["div","x",["add",["mul",2,"x"],4]]],4]"#,
            #"["eq",["div",["add",["mul",-2,"x"],3],["add","x",-1]],["sqrt",["add",["pow","x",2],["mul",-2,"x"],-2]]]"#,
        ] {
            let solve = try ExamplesAfterCancelTests.Slow(try Self.solve(equation))
            let cancelled = try await ExamplesAfterCancelTests.cancel(solve, at: .seconds(3), in: queue)
            let next = try await queue.submit(try Self.solve(#"["eq",["abs","x"],2]"#), for: Self.owner).result
            #expect(next.remark == [.realSolutionsOnly])
            #expect(ProcessorTime.ofProcess - cancelled < .seconds(5), "\(equation)")
        }
    }

    /// atan 1 + atan 2 + atan 3 is π, which SymPy cannot show, so the
    /// determinant is zero and SymPy cannot say so.
    @Test func aSingularMatrixWhoseZeroIsHiddenHasNoInverseAndNoReduction() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let hidden = try Self.structure(
            #"["matrix",[["add",["atan",1],["atan",2],["atan",3]],["constant","pi"]],[1,1]]"#)
        let requests = [
            EngineRequest(operation: .inverse, expression: hidden, arguments: []),
            EngineRequest(operation: .rowReduce, expression: hidden, arguments: []),
        ]
        for request in requests {
            await #expect(throws: EngineError.failed(.couldNotDoThis), "\(request.operation)") {
                try await queue.submit(request, for: Self.owner).result
            }
        }
    }

    @Test func aMatrixThatDoesNotAllowAnOperationSaysWhyAndMatricesMultiply() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let singular = EngineRequest(
            operation: .inverse, expression: try Self.structure(#"["matrix",[1,2],[2,4]]"#), arguments: [])
        let wide = EngineRequest(
            operation: .determinant, expression: try Self.structure(#"["matrix",[1,2,3],[4,5,6]]"#), arguments: [])
        for (request, sentence) in [(singular, Sentence.noInverse), (wide, .notSquare)] {
            await #expect(throws: EngineError.failed(sentence), "\(request.operation)") {
                try await queue.submit(request, for: Self.owner).result
            }
        }
        let product = EngineRequest(
            operation: .simplify,
            expression: try Self.structure(#"["mul",["matrix",[1,2],[3,4]],["matrix",[0,1],[1,0]]]"#), arguments: [])
        let result = try await queue.submit(product, for: Self.owner).result
        #expect(result.forms.first?.expression == (try Self.structure(#"["matrix",[2,1],[4,3]]"#)))
        let mismatched = EngineRequest(
            operation: .simplify,
            expression: try Self.structure(#"["add",["matrix",[1,2],[3,4]],["matrix",[1,2,3]]]"#), arguments: [])
        await #expect(throws: EngineError.failed(.shapesDoNotFit)) {
            try await queue.submit(mismatched, for: Self.owner).result
        }
    }
}
