import ExpressionCore

@testable import EngineInterface

/// An engine that holds every call until the test steps it. A call ends with
/// its answer, or, if it was told to stop and the step honours that, by
/// throwing `.cancelled`. It counts calls of every kind at once. A trace makes
/// two calls, known by the three places and by the operation it asks for.
actor SteppedEngine: Engine {
    enum Kind: String, Sendable { case line, forms, trace, heights, points }

    struct Call: Sendable, Equatable {
        let number: Int
        let kind: Kind
        let key: Int
        /// Its task was cancelled while the engine had it.
        var told = false
    }

    let state = EngineState.ready
    private(set) var calls: [Call] = []
    private(set) var mostAtOnce = 0
    private var atOnce = 0
    private var held: [Int: CheckedContinuation<Bool, Never>] = [:]

    /// The calls that are held. One that has been stepped is none of them,
    /// though it may be yet to end: a trace's first call is not to be taken
    /// for its second.
    var open: [Call] { calls.filter { held[$0.number] != nil } }

    func states() -> AsyncStream<EngineState> {
        let (stream, watcher) = AsyncStream<EngineState>.makeStream()
        watcher.yield(.ready)
        return stream
    }

    /// How many calls for `key` of `kind` began.
    func began(_ kind: Kind, _ key: Int) -> Int {
        calls.count { $0.kind == kind && $0.key == key }
    }

    /// Ends the call that is held: with its answer, or, when `stopping` and it
    /// was told to stop, as a stopped call. `nil` if none is held.
    @discardableResult
    func step(stopping: Bool) -> Bool? {
        guard let call = open.first else { return nil }
        let answers = !(stopping && call.told)
        held.removeValue(forKey: call.number)?.resume(returning: answers)
        return answers
    }

    private func tell(_ number: Int) {
        calls[number].told = true
    }

    private func hold(_ kind: Kind, _ key: Int) async throws(EngineError) {
        atOnce += 1
        mostAtOnce = max(mostAtOnce, atOnce)
        let number = calls.count
        calls.append(Call(number: number, kind: kind, key: key))
        let answers = await withTaskCancellationHandler {
            await withCheckedContinuation { (gate: CheckedContinuation<Bool, Never>) in
                held[number] = gate
            }
        } onCancel: {
            Task { await self.tell(number) }
        }
        atOnce -= 1
        if !answers { throw .cancelled }
    }

    func calculate(_ request: EngineRequest) async throws(EngineError) -> EngineResult {
        let key = Numbered.key(request.expression)
        try await hold(request.operation == .approximate ? .trace : .line, key)
        return Numbered.result(key)
    }

    func forms(_ request: FormsRequest) async throws(EngineError) -> EngineResult {
        let key = Numbered.key(request.expression)
        try await hold(.forms, key)
        return Numbered.result(key)
    }

    func heights(_ request: HeightsRequest) async throws(EngineError) -> [Double?] {
        let key = Int(request.points[0])
        try await hold(request.points.count == 3 ? .trace : .heights, key)
        return Numbered.heights(key)
    }

    func points(_ request: PointsRequest) async throws(EngineError) -> FoundPoints {
        let key = Int(request.places[0].lowerBound)
        try await hold(.points, key)
        return Numbered.found(key)
    }
}

/// What each request came to, by its number.
actor Outcomes {
    private(set) var all: [Int: String] = [:]

    func record(_ number: Int, _ outcome: String) {
        all[number] = all[number].map { "\($0) AND AGAIN \(outcome)" } ?? outcome
    }
}

enum Numbered {
    static let nameX = Name("x")!

    static func key(_ expression: Structure) -> Int {
        if case .whole(let number) = expression { Int(number.digits) ?? -1 } else { -1 }
    }

    static func whole(_ number: Int) -> Structure { .whole(WholeNumber(digits: String(number))!) }
    static func line(_ number: Int) -> EngineRequest {
        EngineRequest(operation: .simplify, expression: whole(number), arguments: [])
    }
    static func refused(_ number: Int) -> EngineRequest {
        EngineRequest(operation: .solve, expression: whole(number), arguments: [])
    }
    static func forms(_ number: Int) -> FormsRequest { FormsRequest(whole(number)) }
    static func heightsRequest(_ number: Int) -> HeightsRequest {
        HeightsRequest(.name(nameX), of: nameX, at: [Double(number)])
    }
    /// The height of x at `number`, which every double it asks for is.
    static func traceRequest(_ number: Int) -> TraceRequest {
        TraceRequest(.name(nameX), of: nameX, at: whole(number), near: Double(number), hair: 0)
    }
    static func pointsRequest(_ number: Int) -> PointsRequest {
        PointsRequest(.name(nameX), of: nameX, in: [Double(number)..<Double(number) + 1])
    }

    static func result(_ number: Int) -> EngineResult {
        EngineResult(EngineResult.Form(whole(number)), check: .unchecked)
    }
    static func heights(_ number: Int) -> [Double?] { [Double(number) + 0.5] }
    static func found(_ number: Int) -> FoundPoints {
        FoundPoints([CurvePoint([.root], across: result(number), height: nil)], looked: 1)
    }

    static func name(_ error: EngineError) -> String {
        switch error {
        case .cancelled: "cancelled"
        case .superseded: "superseded"
        case .failed(let sentence): "failed(\(sentence))"
        }
    }

    /// What a submission came to, against the answer `number` should have.
    static func outcome(of calculation: Calculation, _ number: Int) async -> String {
        do throws(EngineError) {
            let result = try await calculation.result
            return result == Numbered.result(number) ? "ok" : "WRONG ANSWER \(result)"
        } catch {
            return name(error)
        }
    }

    static func heights(_ number: Int, in window: CurveWindow, _ queue: EngineQueue) async -> String {
        do throws(EngineError) {
            let heights = try await queue.heights(heightsRequest(number), in: window)
            return heights == Numbered.heights(number) ? "ok" : "WRONG ANSWER \(heights)"
        } catch {
            return name(error)
        }
    }

    static func points(_ number: Int, in window: CurveWindow, _ queue: EngineQueue) async -> String {
        do throws(EngineError) {
            let found = try await queue.points(pointsRequest(number), in: window)
            return found == Numbered.found(number) ? "ok" : "WRONG ANSWER \(found)"
        } catch {
            return name(error)
        }
    }

    static func trace(
        _ number: Int, in window: CurveWindow, _ queue: EngineQueue, within limit: Duration,
        on clock: any Clock<Duration>
    ) async -> String {
        do throws(EngineError) {
            switch try await queue.trace(traceRequest(number), in: window, within: limit, on: clock) {
            case .found(.value(let height, isApproximate: false)):
                return height.number == String(number) ? "ok" : "WRONG ANSWER \(height)"
            case .found(let height): return "WRONG ANSWER \(height)"
            case .outOfTime: return "outOfTime"
            case .interrupted: return "interrupted"
            }
        } catch {
            return name(error)
        }
    }

    static func slow(
        _ number: Int, in window: CurveWindow, _ queue: EngineQueue, within limit: Duration,
        on clock: any Clock<Duration>
    ) async -> String {
        do throws(EngineError) {
            switch try await queue.slowPoints(pointsRequest(number), in: window, within: limit, on: clock) {
            case .found(let found): return found == Numbered.found(number) ? "ok" : "WRONG ANSWER \(found)"
            case .outOfTime: return "outOfTime"
            case .interrupted: return "interrupted"
            }
        } catch {
            return name(error)
        }
    }
}
