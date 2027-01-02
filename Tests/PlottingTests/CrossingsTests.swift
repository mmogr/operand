import EngineInterface
import ExpressionCore
import TestSupport
import Testing

@testable import Plotting

/// What is marked of a system is what the engine's reply says, and what is said where
/// that is less than every solution, or none.
@Suite(.timeLimit(.minutes(1)))
struct CrossingsTests {
    private static let axes = (across: Name("x")!, upward: Name("y")!)
    private static let curves = [RequestOwner(4), RequestOwner(5)]
    private static let request = solving("x", "y")

    /// What asks for the letters, of as many equations, each of one of them and of a.
    private static func solving(_ letters: String...) -> EngineRequest {
        let names = letters.map { Structure.name(Name($0)!) }
        let rows = names.map { Structure.operation(.equation, [$0, .name(Name("a")!)]) }
        return EngineRequest(
            operation: .solve, expression: .operation(.system, rows), arguments: [.operation(.list, names)])
    }

    /// The engine's result with the `cases`, each as it writes it.
    private static func result(_ cases: String..., to request: EngineRequest = request) throws -> EngineResult {
        let written = #"{"version":6,"cases":[\#(cases.map { "{\($0)}" }.joined(separator: ","))]}"#
        guard case .result(let result) = try EngineReply(encoded: Array(written.utf8), to: request) else {
            throw EngineError.failed(.couldNotDoThis)
        }
        return result
    }

    private static func forms(_ expression: String, rounded: String? = nil) -> String {
        let other = rounded.map { #",{"expression":\#($0),"approximate":true}"# } ?? ""
        return #""checked":"symbolically","forms":[{"expression":\#(expression),"approximate":false}\#(other)]"#
    }

    private static func pair(_ across: String, _ upward: String) -> String {
        #"["system",["eq","x",\#(across)],["eq","y",\#(upward)]]"#
    }

    private static func list(_ items: String...) -> String { #"["list",\#(items.joined(separator: ","))]"# }

    private static func crossings(_ result: EngineResult) -> Crossings { Crossings(result, over: axes, on: curves) }

    private static func places(_ crossings: Crossings) -> [[Double]] {
        crossings.points.map { [$0.place.across, $0.place.height] }
    }

    @Test func aPairIsAPointOfEveryRowWithItsExactPlace() throws {
        let root = #"["sqrt",2]"#
        let rounded = #"["decimal",1414213562,9]"#
        let found = Self.crossings(
            try Self.result(Self.forms(Self.pair(root, "-2"), rounded: Self.pair(rounded, "-2"))))
        let point = try #require(found.points.first)
        #expect(found.points.count == 1 && found.sentence == nil)
        #expect(point.kinds == [.intersection] && point.curves == Self.curves)
        #expect(point.across.forms.map(\.isApproximate) == [false, true] && point.across.check == .symbolic)
        #expect(point.height == Marks.whole("2", isNegative: true))
        #expect(Self.places(found) == [[1.414213562, -2]])
    }

    @Test func anAnswerInDecimalsIsMarkedAtThem() throws {
        let decimals = Self.pair(#"["decimal",25,1]"#, #"["decimal",-125,2]"#)
        let result = try Self.result(
            #""checked":"symbolically","forms":[{"expression":\#(decimals),"approximate":true}]"#)
        let found = Self.crossings(result)
        #expect(Self.places(found) == [[2.5, -1.25]] && found.sentence == nil)
        #expect(found.points[0].across.forms.map(\.isApproximate) == [true])
    }

    /// x² + y² = 4 and y = x: a curved system is marked as any other, each solution once,
    /// and two as far across are two.
    @Test func aCircleAndALineAreMarkedAtEachPlaceTheyCross() throws {
        let root = #"["sqrt",2]"#
        let minus = #"["mul",-1,["sqrt",2]]"#
        let near = #"["decimal",1414213562,9]"#
        let below = #"["decimal",-1414213562,9]"#
        let result = try Self.result(
            Self.forms(
                Self.list(Self.pair(minus, minus), Self.pair(root, root)),
                rounded: Self.list(Self.pair(below, below), Self.pair(near, near))))
        let found = Self.crossings(result)
        #expect(Self.places(found) == [[-1.414213562, -1.414213562], [1.414213562, 1.414213562]])
        #expect(found.sentence == nil && found.points.allSatisfy { $0.across.forms.count == 2 })
        let upright = Self.list(Self.pair("2", "-1"), Self.pair("2", "1"))
        let two = Self.crossings(try Self.result(Self.forms(upright)))
        #expect(Self.places(two) == [[2, -1], [2, 1]] && Set(two.points.map(\.id)).count == 2)
    }

    /// A result, how many marks it gives, and what is said.
    private struct Example {
        let result: EngineResult, count: Int, says: String?

        init(_ result: EngineResult, _ count: Int, _ says: String?) {
            (self.result, self.count, self.says) = (result, count, says)
        }
    }

    @Test func whatIsNoPlaceIsNotMarkedAndSaysWhy() throws {
        let none = " No crossing is marked."
        let imaginary = #"["constant","i"]"#
        let solved = Self.forms(Self.pair("2", "1"))
        let inThree = Self.solving("x", "y", "z")
        func three(_ last: String) -> String { #"["system",["eq","x",2],["eq","y",1],["eq","z",\#(last)]]"# }
        let examples: [Example] = [
            Example(try Self.result(#""failed":"no-solution""#), 0, Sentence.noSolution.text),
            Example(
                try Self.result(Self.forms(Self.pair(#"["add",3,["mul",-1,["free",1]]]"#, #"["free",1]"#))), 0,
                "There is no end of solutions." + none
            ),
            Example(try Self.result(Self.forms(Self.pair(imaginary, "1"))), 0, "Not every solution is real." + none),
            Example(
                try Self.result(Self.forms(Self.list(Self.pair(imaginary, "1"), Self.pair("2", "1")))), 1,
                "Not every solution is real."
            ),
            // x² + y² = 0 twice: the curves meet at one place, and the family is not real.
            Example(
                try Self.result(
                    Self.forms(
                        Self.list(
                            Self.pair("0", "0"), Self.pair(#"["mul",["constant","i"],["free",1]]"#, #"["free",1]"#)))),
                1, "Not every solution is real."
            ),
            Example(
                try Self.result(Self.forms(Self.pair(#""a""#, "1"))), 0,
                "The solutions turn on other letters." + none
            ),
            Example(
                try Self.result(
                    #""where":[["ne","a",0]],"# + solved, #""where":[["eq","a",0]],"failed":"no-solution""#),
                0, "The solutions turn on other letters." + none
            ),
            Example(
                try Self.result(Self.forms(#"["system",["eq","x",2],["eq","z",1]]"#), to: Self.solving("x", "z")), 0,
                "The solutions do not give both x and y." + none
            ),
            // What a third unknown is does not matter, nor how many it is.
            Example(try Self.result(Self.forms(three(#"["free",1]"#)), to: inThree), 1, nil),
            Example(try Self.result(Self.forms(Self.list(three("-1"), three("1"))), to: inThree), 1, nil),
        ]
        for (index, example) in examples.enumerated() {
            let found = Self.crossings(example.result)
            #expect(found.points.count == example.count && found.sentence == example.says, "\(index)")
        }
    }

    /// `SymPyEngineTests` holds the real engine's answers to the same lines to the same rule.
    @Test func twoHundredAndFortyPairsOfLinesAreMarkedWhereTheyCross() throws {
        var counts: [Int] = [0, 0, 0]
        for pair in LinePair.drawn {
            switch pair.meeting {
            case .crossing(let across, let upward):
                counts[0] += 1
                let solved = Self.pair(across.encoded, upward.encoded)
                let found = Self.crossings(try Self.result(Self.forms(solved), to: pair.request))
                let point = try #require(found.points.first)
                #expect(found.points.count == 1 && found.sentence == nil, "\(pair)")
                let exact = [point.across, point.height].compactMap { $0?.forms.first?.expression }
                let written = try exact.map { String(bytes: try $0.encodedExpression(), encoding: .utf8) }
                #expect(written == [across.encoded, upward.encoded], "\(pair)")
                let away = (point.place.across - across.value, point.place.height - upward.value)
                #expect(abs(away.0) < 1e-12 && abs(away.1) < 1e-12, "\(pair)")
            case .endless:
                counts[1] += 1
                let free = Self.forms(Self.pair(#"["free",1]"#, #"["add",1,["free",1]]"#))
                #expect(Self.crossings(try Self.result(free, to: pair.request)).points.isEmpty, "\(pair)")
            case .apart: counts[2] += 1
            }
        }
        #expect(counts[0] > 180 && counts[1] > 20 && counts[2] > 20, "\(counts)")
    }

    /// The request goes as it is, and its decimals are asked for after it. What the engine
    /// refuses marks nothing, and says so after the engine's own words.
    @Test func theEngineIsAskedTheRequestItselfAndThenItsDecimals() async throws {
        let exact = try Self.result(Self.forms(Self.pair(#"["sqrt",2]"#, "1")))
        let asked = try #require(exact.decimalsToAsk)
        let decimals = EngineResult(
            .init(asked.expression),
            otherForms: [
                .init(.operation(.equation, [.name(Self.axes.across), Marks.form(Marks.rootTwo).expression]))
            ], check: .unchecked)
        let engine = ScriptedEngine(script: [Self.request: .result(exact)], forms: [asked: .result(decimals)])
        func found(_ engine: ScriptedEngine) async -> Crossings? {
            await EngineQueue(engine).crossings(
                Self.request, over: Self.axes, on: Self.curves, as: RequestOwner(9), clock: TestClock())
        }
        let marked = try #require(await found(engine))
        #expect(Self.places(marked) == [[Marks.rootValue, 1]] && marked.points[0].across.forms.count == 2)
        #expect(await engine.events == [.began(Self.request), .ended(Self.request)])
        #expect(await engine.formsAsked == [asked])
        let refused = try #require(await found(ScriptedEngine(script: [Self.request: .failure(.cannotSolve)])))
        #expect(refused.points.isEmpty && refused.sentence == Sentence.cannotSolve.text + " No crossing is marked.")
    }

    /// One that takes long is asked for again after the curves, and then given up.
    @Test func aSystemThatTakesLongLetsTheCurvesInAndIsThenGivenUp() async throws {
        let clock = TestClock()
        let engine = ScriptedEngine(script: [Self.request: .held(.failure(.cannotSolve))], curve: { $0 })
        let queue = EngineQueue(engine)
        async let found = queue.crossings(
            Self.request, over: Self.axes, on: Self.curves, as: RequestOwner(9), clock: clock)
        await clock.waitUntilSleeping(1)
        async let heights = queue.heights(
            HeightsRequest(.name(Self.axes.across), of: Self.axes.across, at: [1]),
            in: queue.window(for: RequestOwner(4)))
        await clock.move(by: EngineQueue.limitBeforeCurves)
        #expect(try await heights == [1])
        await clock.waitUntilSleeping(1)
        await clock.move(by: EngineQueue.limitAfterCurves)
        #expect(await found == Crossings(none: "This takes too long to solve here."))
        #expect(await engine.events.count { $0 == .began(Self.request) } == 2)
    }
}
