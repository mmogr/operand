import EngineInterface
import ExpressionCore
import Operations

/// An engine the contract is run against: one that is made ready to answer
/// the operation table's examples, and a request it works on until it is
/// cancelled.
public struct EngineUnderTest: Sendable, CustomStringConvertible {
    public let description: String
    public let make: @Sendable () -> any Engine
    public let endless: EngineRequest

    public init(_ description: String, make: @escaping @Sendable () -> any Engine, endless: EngineRequest) {
        self.description = description
        self.make = make
        self.endless = endless
    }

    /// A request no example is, for a script to hold until it is cancelled.
    public static let endlessRequest = EngineRequest(
        operation: .simplify, expression: .name(Name("endless")!), arguments: [])

    /// The scripted engine, which stands in for a real one.
    public static let scripted = EngineUnderTest(
        "the scripted engine", make: { ScriptedEngine.answeringExamples(endless: endlessRequest) },
        endless: endlessRequest)
}

/// What the contract found an engine does otherwise than it says.
public struct ContractViolation: Error, CustomStringConvertible {
    public let description: String
}

/// The engine's contract, as `Engine` and `EngineQueue` state it, held by
/// what any engine can be asked: the operation table's examples, the
/// heights of 1/x, the root of x, and a request that runs until it is cancelled. Each check throws a
/// `ContractViolation` naming what it found; each test target that has an
/// engine runs every check against it, as its `EngineContractTests`.
public enum EngineContract {
    private static let one = RequestOwner(1)
    private static let two = RequestOwner(2)

    private static var examples: [ExampleRequest] { ExampleRequest.all }

    public static func everyExampleGivesItsResult(_ engine: EngineUnderTest) async throws {
        let queue = EngineQueue(engine.make())
        for example in examples {
            let result = try await queue.submit(example.request, for: one).result
            try require(result.forms.first?.expression == example.result.forms.first?.expression, example.name)
            // An answer of several unknowns is no one form.
            if example.result.forms.isEmpty {
                try require(result == example.result, example.name)
                continue
            }
            // A decimal is asked for; a solution and an antiderivative are
            // checked before they are given.
            let approximate = example.request.operation == .approximate
            try require(result.forms.first?.isApproximate == approximate, "\(example.name): approximate")
            if [.solve, .integrate, .eigenvalues].contains(example.request.operation) {
                try require(result.check != .unchecked, "\(example.name): checked")
            }
        }
        try require(await queue.state == .ready, "the state after the examples")
    }

    /// 1/x at three points, and its heights there.
    public static let reciprocal = HeightsRequest(
        .operation(.div, [.whole(WholeNumber(digits: "1")!), .name(Name("x")!)]), of: Name("x")!, at: [0.5, 0, -2])
    public static let reciprocalHeights: [Double?] = [2, nil, -0.5]

    public static func heightsAreOneForEachPointInOrder(_ engine: EngineUnderTest) async throws {
        let queue = EngineQueue(engine.make())
        let heights = try await queue.heights(reciprocal, in: queue.window(for: one))
        try require(heights == reciprocalHeights, "the heights of 1/x")
    }

    /// The line x marked from -1 up to 2, and the root it has there.
    public static let line = PointsRequest(.name(Name("x")!), of: Name("x")!, in: [-1..<0.5, 0.5..<2])
    public static let rootOfTheLine: FoundPoints = {
        let zero = EngineResult(.init(.whole(WholeNumber(digits: "0")!)), check: .symbolic)
        return FoundPoints([CurvePoint([.root], across: zero, height: zero)], looked: 2)
    }()

    public static func pointsAreThoseOnTheCurve(_ engine: EngineUnderTest) async throws {
        let queue = EngineQueue(engine.make())
        let found = try await queue.points(line, in: queue.window(for: one))
        try require(found == rootOfTheLine, "the root of x")
    }

    public static func aCancelledRequestThrowsCancelled(_ engine: EngineUnderTest) async throws {
        let queue = EngineQueue(engine.make())
        let example = try first()
        let endless = await queue.submit(engine.endless, for: one)
        let after = await queue.submit(example.request, for: two)
        endless.cancel()
        try await expect(.cancelled, "the cancelled request") { try await endless.result }
        try require(try await after.result == example.result, "the request after the cancel")
    }

    public static func cancellingTheAwaitingTaskCancels(_ engine: EngineUnderTest) async throws {
        let queue = EngineQueue(engine.make())
        let endless = await queue.submit(engine.endless, for: one)
        let waiter = Task { try await endless.result }
        waiter.cancel()
        try await expect(.cancelled, "the cancelled task") { try await waiter.value }
        try await expect(.cancelled, "the request") { try await endless.result }
    }

    public static func aNewerRequestSupersedesTheOlder(_ engine: EngineUnderTest) async throws {
        let queue = EngineQueue(engine.make())
        let example = try last()
        let older = await queue.submit(engine.endless, for: one)
        let newer = await queue.submit(example.request, for: one)
        try await expect(.superseded, "the older request") { try await older.result }
        try require(try await newer.result == example.result, "the newer request")
    }

    public static func anotherOwnersRequestWaitsItsTurn(_ engine: EngineUnderTest) async throws {
        let queue = EngineQueue(engine.make())
        let example = try first()
        let earlier = await queue.submit(example.request, for: one)
        let endless = await queue.submit(engine.endless, for: two)
        try require(try await earlier.result == example.result, "the first request")
        endless.cancel()
        try await expect(.cancelled, "the other owner's request") { try await endless.result }
    }

    public static func aResultIsTheSameAtEveryAwait(_ engine: EngineUnderTest) async throws {
        let queue = EngineQueue(engine.make())
        let calculation = await queue.submit(try first().request, for: one)
        let result = try await calculation.result
        calculation.cancel()
        try require(try await calculation.result == result, "the result awaited again")
    }

    public static func aRequestPastTheBoundsIsRefused(_ engine: EngineUnderTest) async throws {
        let queue = EngineQueue(engine.make())
        let long = Structure.operation(.add, Array(repeating: .name(Name("x")!), count: Structure.maximumNodes))
        let wide = Structure.whole(WholeNumber(digits: String(repeating: "7", count: Structure.maximumEncodedBytes))!)
        for structure in [deep(), long, wide] {
            let asExpression = EngineRequest(operation: .simplify, expression: structure, arguments: [])
            let asArgument = EngineRequest(
                operation: .differentiate, expression: .name(Name("x")!), arguments: [structure])
            for request in [asExpression, asArgument] {
                try await expect(.failed(.tooLarge), "a request past the bounds") {
                    try await queue.submit(request, for: one).result
                }
            }
        }
        let example = try first()
        try require(try await queue.submit(example.request, for: one).result == example.result, "the next request")
    }

    public static func aRequestPastTheBoundsStillSupersedes(_ engine: EngineUnderTest) async throws {
        let queue = EngineQueue(engine.make())
        let older = await queue.submit(engine.endless, for: one)
        let newer = await queue.submit(EngineRequest(operation: .simplify, expression: deep(), arguments: []), for: one)
        try await expect(.superseded, "the older request") { try await older.result }
        try await expect(.failed(.tooLarge), "the newer request") { try await newer.result }
    }

    /// A structure one level deeper than the encoded form allows.
    private static func deep() -> Structure {
        var deep = Structure.name(Name("x")!)
        for _ in 0..<Structure.maximumDepth { deep = .operation(.abs, [deep]) }
        return deep
    }

    private static func first() throws -> ExampleRequest {
        guard let example = examples.first else { throw ContractViolation(description: "no example") }
        return example
    }

    private static func last() throws -> ExampleRequest {
        guard let example = examples.last else { throw ContractViolation(description: "no example") }
        return example
    }

    private static func require(_ condition: Bool, _ what: String) throws {
        guard condition else { throw ContractViolation(description: "not as the contract says: \(what)") }
    }

    /// Throws unless `body` throws `error`.
    private static func expect<Success>(
        _ error: EngineError, _ what: String, _ body: () async throws -> Success
    ) async throws {
        do {
            _ = try await body()
        } catch let found as EngineError where found == error {
            return
        } catch {
            throw ContractViolation(description: "\(what) threw \(error), not as the contract says")
        }
        throw ContractViolation(description: "\(what) threw nothing, not as the contract says")
    }
}
