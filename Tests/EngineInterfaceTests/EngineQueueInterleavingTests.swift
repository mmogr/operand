import EngineInterface
import ExpressionCore
import TestSupport
import Testing

/// Requests submitted, cancelled, superseded and released in an order drawn
/// from a seed, with what the queue promises checked at the end of each run.
/// The draws are the same for a seed; how the tasks interleave is not, and
/// the promises hold whatever it is.
@Suite(.timeLimit(.minutes(1)))
struct EngineQueueInterleavingTests {
    private static let count = 40
    private static let refused = Sentence.noSolution

    /// What the requests submitted in a run were, and which were cancelled.
    private struct Run {
        var submitted: [(owner: Int, calculation: Calculation)] = []
        var cancelled: Set<Int> = []
    }

    @Test(arguments: 1...60)
    func eachRequestEndsOnceInTurnAndOnlyAsItsCancelsAndOwnersAllow(seed: Int) async throws {
        var random = SplitMix(seed: UInt64(seed))
        let engine = ScriptedEngine(script: Self.script(&random))
        let run = await Self.run(EngineQueue(engine), engine, &random)
        var outcomes: [Result<EngineResult, EngineError>] = []
        for (_, calculation) in run.submitted {
            do throws(EngineError) {
                outcomes.append(.success(try await calculation.result))
            } catch {
                outcomes.append(.failure(error))
            }
        }
        let events = await engine.events
        #expect(await engine.mostAtOnce == 1, "seed \(seed)")
        #expect(Self.inTurn(events), "seed \(seed)")
        for (number, outcome) in outcomes.enumerated() {
            let ended = events.contains(.ended(EngineQueueTests.request(number)))
            let superseded = run.submitted.dropFirst(number + 1).contains { $0.owner == run.submitted[number].owner }
            switch outcome {
            case .success(let result):
                #expect(result == EngineQueueTests.result(number) && ended, "seed \(seed), \(number)")
            case .failure(.failed(let sentence)):
                #expect(sentence == Self.refused && ended, "seed \(seed), \(number)")
            case .failure(.superseded): #expect(superseded, "seed \(seed), \(number)")
            case .failure(.cancelled): #expect(run.cancelled.contains(number), "seed \(seed), \(number)")
            }
        }
    }

    /// A reply drawn for each request: a result, a failure, or either held.
    private static func script(_ random: inout SplitMix) -> [EngineRequest: ScriptedEngine.Reply] {
        var script: [EngineRequest: ScriptedEngine.Reply] = [:]
        for number in 0..<count {
            let result = EngineQueueTests.result(number)
            let replies: [ScriptedEngine.Reply] = [
                .result(result), .failure(refused), .held(.result(result)), .heldPastCancel(.result(result)),
            ]
            script[EngineQueueTests.request(number)] = replies[random.below(replies.count)]
        }
        return script
    }

    /// Submits `count` requests for three owners, cancelling and releasing
    /// as drawn between them, then releases every request.
    private static func run(_ queue: EngineQueue, _ engine: ScriptedEngine, _ random: inout SplitMix) async -> Run {
        var run = Run()
        while run.submitted.count < count {
            switch random.below(4) {
            case 0, 1:
                let owner = random.below(3)
                let request = EngineQueueTests.request(run.submitted.count)
                run.submitted.append((owner, await queue.submit(request, for: RequestOwner(owner))))
            case 2 where !run.submitted.isEmpty:
                let number = random.below(run.submitted.count)
                run.submitted[number].calculation.cancel()
                run.cancelled.insert(number)
            default:
                await engine.release(EngineQueueTests.request(random.below(count)))
            }
            await Task.yield()
        }
        for number in 0..<count { await engine.release(EngineQueueTests.request(number)) }
        return run
    }

    /// Whether each request the engine began ended or stopped before the
    /// next began, and the engine began them in the order submitted, each
    /// once.
    private static func inTurn(_ events: [ScriptedEngine.Event]) -> Bool {
        var open: EngineRequest?
        var began: [EngineRequest] = []
        for event in events {
            switch event {
            case .began(let request):
                guard open == nil else { return false }
                open = request
                began.append(request)
            case .stopped(let request), .ended(let request):
                guard open == request else { return false }
                open = nil
            case .beganHeights, .stoppedHeights, .endedHeights, .beganPoints, .stoppedPoints, .endedPoints:
                return false
            }
        }
        let numbers = began.map { request -> Int in
            if case .whole(let number) = request.expression { Int(number.digits) ?? -1 } else { -1 }
        }
        return open == nil && numbers == numbers.sorted() && Set(numbers).count == numbers.count
    }
}

/// SplitMix64: the same numbers for the same seed.
struct SplitMix {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    /// A number from 0 up to, and not including, `bound`.
    mutating func below(_ bound: Int) -> Int {
        state &+= 0x9E37_79B9_7F4A_7C15
        var mixed = state
        mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
        mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
        return Int((mixed ^ (mixed >> 31)) % UInt64(bound))
    }
}
