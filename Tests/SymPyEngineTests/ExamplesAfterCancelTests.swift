import EngineInterface
import ExpressionCore
import TestSupport
import Testing

/// A calculation cancelled partway leaves the engine whole: every worked
/// example of the operation table still gives the table's result, form for
/// form, checked as the table says.
///
/// Each calculation here runs for many times the longest depth it is
/// cancelled at. A depth is how long after the interpreter is given the call
/// the cancel is sent; where in SymPy it lands is not asserted. The
/// interpreter is watched: Python must stop the call with a
/// KeyboardInterrupt, after which its state is put back. A calculation that
/// ends first fails the test.
///
/// The examples can fill tables of SymPy's that putting the state back
/// empties. So at each depth the calculation is cancelled once, after the
/// examples of the depth before, and then, after the examples again, twice
/// in a row, the second with no example between.
@Suite(.serialized, .timeLimit(.minutes(5)))
struct ExamplesAfterCancelTests {
    private static let owner = RequestOwner(1)
    private static let depths: [Duration] = [10, 20, 40, 80, 160, 320, 640].map { .milliseconds($0) }

    /// A calculation to cancel, in its encoded form and as it is asked for.
    struct Slow {
        let bytes: [UInt8]
        let submit: (EngineQueue) async -> Calculation

        init(_ request: EngineRequest) throws {
            bytes = try request.encoded()
            submit = { await $0.submit(request, for: owner) }
        }

        init(_ request: FormsRequest) throws {
            bytes = try request.encoded()
            submit = { await $0.submit(request, for: owner) }
        }
    }

    private static func structure(_ expression: String) throws -> Structure {
        try Structure(encoded: Array(#"{"version":1,"expression":\#(expression)}"#.utf8))
    }

    /// √(x + a) + √(x + b) + √(x + c) = d, for x.
    private static var solve: Slow {
        get throws {
            let roots = ["a", "b", "c"].map { #"["sqrt",["add","x","\#($0)"]]"# }.joined(separator: ",")
            return try Slow(
                EngineRequest(
                    operation: .solve, expression: try structure(#"["eq",["add",\#(roots)],"d"]"#),
                    arguments: [try structure(#""x""#)]))
        }
    }

    @Test func everyExampleGivesItsResultAfterASolveIsCancelledPartway() async throws {
        try await Self.everyExampleGivesItsResult(afterCancelling: Self.solve)
    }

    /// Solve builds the equation as typed with SymPy's evaluation turned
    /// off, then turns it on again, early in its call. A cancel that lands as
    /// it is turned on again leaves it off, for every later request, until
    /// the state is put back. So the solve is cancelled 600 times, each sent
    /// within 4 ms of the interpreter being given the call, before the
    /// examples are asked for. How many land there is not known.
    @Test func everyExampleGivesItsResultAfterASolveIsCancelledAtManyPointsOfItsStart() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let solve = try Self.solve
        for _ in 1...3 {
            for step in 1...200 { try await Self.cancel(solve, at: .microseconds(20 * step), in: queue) }
        }
        try await Self.everyExampleGivesItsResult(in: queue, "after the cancels")
    }

    /// ∫ 1/(x⁵ + x + 1) dx.
    @Test func everyExampleGivesItsResultAfterAnIntegralIsCancelledPartway() async throws {
        let integral = EngineRequest(
            operation: .integrate, expression: try Self.structure(#"["div",1,["add",["pow","x",5],"x",1]]"#),
            arguments: [try Self.structure(#""x""#)])
        try await Self.everyExampleGivesItsResult(afterCancelling: Slow(integral))
    }

    /// The sum of sin(kx)/(cos((k + 1)x) + y + k) for k from 2 to 7.
    @Test func everyExampleGivesItsResultAfterASimplifyIsCancelledPartway() async throws {
        let terms = (2...7).map {
            #"["div",["sin",["mul",\#($0),"x"]],["add",["cos",["mul",\#($0 + 1),"x"]],"y",\#($0)]]"#
        }
        let sum = try Self.structure(#"["add",\#(terms.joined(separator: ","))]"#)
        try await Self.everyExampleGivesItsResult(
            afterCancelling: Slow(EngineRequest(operation: .simplify, expression: sum, arguments: [])))
    }

    /// Those of a 5×5 matrix with a name in each place of its diagonal.
    @Test func everyExampleGivesItsResultAfterEigenvaluesAreCancelledPartway() async throws {
        let names = ["a", "b", "c", "d", "f"]
        let rows = names.indices.map { row in
            let cells = names.indices.map { $0 == row ? #""\#(names[row])""# : "\(row * $0 + row + 1)" }
            return "[\(cells.joined(separator: ","))]"
        }
        let matrix = try Self.structure(#"["matrix",\#(rows.joined(separator: ","))]"#)
        try await Self.everyExampleGivesItsResult(
            afterCancelling: Slow(EngineRequest(operation: .eigenvalues, expression: matrix, arguments: [])))
    }

    /// Those of (p + q + r + s + t + u)⁸ expanded, 1,287 terms to factor.
    @Test func everyExampleGivesItsResultAfterARequestForFormsIsCancelledPartway() async throws {
        let power = try Self.structure(#"["pow",["add","p","q","r","s","t","u"],8]"#)
        let expanded = try await EngineQueue(EngineContractTests.engine).submit(
            EngineRequest(operation: .expand, expression: power, arguments: []), for: Self.owner
        ).result
        let forms = FormsRequest(try #require(expanded.forms.first).expression)
        try await Self.everyExampleGivesItsResult(afterCancelling: Slow(forms))
    }

    private static func everyExampleGivesItsResult(afterCancelling slow: Slow) async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        for depth in depths {
            for cancels in 1...2 {
                for _ in 1...cancels { try await cancel(slow, at: depth, in: queue) }
                try await everyExampleGivesItsResult(in: queue, "after \(cancels) at \(depth)")
            }
        }
    }

    private static func everyExampleGivesItsResult(in queue: EngineQueue, _ when: String) async throws {
        for example in ExampleRequest.all {
            let result = try await queue.submit(example.request, for: owner).result
            #expect(result == example.result, "\(example.name), \(when)")
        }
    }

    /// Asks for `slow`, cancels it once its call has run for `depth`, and
    /// requires that the cancel stopped the call while Python ran it. Gives
    /// the processor time the process had taken when it was cancelled.
    @discardableResult
    static func cancel(_ slow: Slow, at depth: Duration, in queue: EngineQueue) async throws -> Duration {
        var events = await EngineContractTests.interpreter.events().makeAsyncIterator()
        let calculation = await slow.submit(queue)
        // The calls of other tests may come first.
        while try #require(await events.next()) != .sent(slow.bytes) {}
        try await ContinuousClock().sleep(for: depth)
        let cancelled = ProcessorTime.ofProcess
        calculation.cancel()
        await #expect(throws: EngineError.cancelled, "at \(depth)") { try await calculation.result }
        try #require(await events.next() == .stopped(.interrupted), "not stopped at \(depth)")
        #expect(await events.next() == .settled)
        #expect(await events.next() == .restored)
        return cancelled
    }
}
