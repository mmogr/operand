/// What the queue's doc comments and docs/what-is-true-today.md promise,
/// written as a model apart from the queue's code: which request the engine
/// has, who waits in which line, who has an answer and which.
struct QueueModel {
    enum Kind: String { case line, forms, trace, heights, points, slow }
    enum Purpose { case drawing, marking, tracing }
    enum Status: Equatable {
        case waiting, running, pausing
        case done(String)

        var name: String {
            switch self {
            case .waiting: "waiting"
            case .running: "in the engine"
            case .pausing: "in the pause"
            case .done: "ended"
            }
        }
    }

    struct Window: Equatable {
        let owner: Int
        let number: Int
        let purpose: Purpose
    }

    struct Request {
        let kind: Kind
        let owner: Int
        let window: Window?
        var status = Status.waiting
        var cancelled = false
        var superseded = false
        /// Stopped to let another in, in this try.
        var interrupted = false
        var timerFired = false
        var stops = 0
        /// Whether the engine has given a trace whether the curve has a point
        /// there, and is asked for its digits.
        var isSecondCall = false
        var elapsed = Duration.zero
        var pauseLeft = Duration.zero
        /// Those of one kind asked again by the same move of the clock may be
        /// in either order.
        var batch = 0
    }

    static let limit = Duration.seconds(1)
    static let pause = Duration.milliseconds(250)
    static let mostStops = 3

    var requests: [Request] = []
    /// Results and other forms, traces, heights, points, slow points.
    var lines: [[Int]] = [[], [], [], [], []]
    /// Whether the last request the engine was given was a trace, and the one
    /// before it.
    var wasTrace = (last: false, before: false)
    /// The slow points whose pause ended in the same move as a trace's.
    var raced: Set<Int> = []
    var running: Int?
    var latest: [Int: Int] = [:]
    /// Each curve's newest window that has asked, for each purpose.
    var newest: [Int: [Purpose: Int]] = [:]
    var moves = 0

    private mutating func add(_ kind: Kind, _ owner: Int, _ window: Window?) -> Int {
        requests.append(Request(kind: kind, owner: owner, window: window))
        requests[requests.count - 1].batch = requests.count
        return requests.count - 1
    }

    /// Whether a request of `kind` stops one of `other`.
    private static func stops(_ kind: Kind, _ other: Kind) -> Bool {
        switch other {
        case .trace: kind == .line || kind == .forms
        case .slow: kind == .line || kind == .forms || kind == .trace || kind == .heights
        default: false
        }
    }

    /// Whether none of those that stop one of `kind` is in line or in the
    /// engine.
    func isQuiet(for kind: Kind) -> Bool {
        !requests.contains { Self.stops($0.kind, kind) && ($0.status == .waiting || $0.status == .running) }
    }

    /// Each pause counts from the end of the last request that stops it.
    private mutating func restartPauses(after kind: Kind) {
        for request in requests.indices
        where requests[request].status == .pausing && Self.stops(kind, requests[request].kind) {
            requests[request].pauseLeft = Self.pause
        }
    }

    private mutating func pause(_ request: Int) {
        requests[request].status = .pausing
        requests[request].pauseLeft = Self.pause
        restartPauses(after: requests[request].kind)
    }

    private mutating func end(_ request: Int, _ outcome: String) {
        let hadAPlace = requests[request].status != .pausing
        requests[request].status = .done(outcome)
        // One that waited to be asked again was not in line or in the engine.
        if hadAPlace { restartPauses(after: requests[request].kind) }
        if requests[request].window == nil, latest[requests[request].owner] == request {
            latest[requests[request].owner] = nil
        }
    }

    private mutating func leave(_ request: Int) {
        for line in lines.indices { lines[line].removeAll { $0 == request } }
    }

    private mutating func supersede(_ request: Int) {
        switch requests[request].status {
        case .waiting:
            leave(request)
            end(request, "superseded")
        case .running: requests[request].superseded = true
        case .pausing: end(request, "superseded")
        case .done: break
        }
    }

    mutating func stop(for kind: Kind) {
        if let running, Self.stops(kind, requests[running].kind) { requests[running].interrupted = true }
        // One that waits is taken out of line, and has spent no try.
        for other in [Kind.trace, .slow] where Self.stops(kind, other) {
            let waiting = lines[Self.line(of: other)]
            lines[Self.line(of: other)] = []
            for request in waiting { pause(request) }
        }
    }

    static func line(of kind: Kind) -> Int {
        switch kind {
        case .line, .forms: 0
        case .trace: 1
        case .heights: 2
        case .points: 3
        case .slow: 4
        }
    }

    mutating func advance() {
        guard running == nil, var line = lines.firstIndex(where: { !$0.isEmpty }) else { return }
        // Heights that wait go before a second trace.
        if line == 1, wasTrace.last, !lines[2].isEmpty { line = 2 }
        let next = lines[line].removeFirst()
        wasTrace = (last: line == 1, before: wasTrace.last)
        run(next)
    }

    mutating func run(_ request: Int) {
        running = request
        requests[request].status = .running
        requests[request].elapsed = .zero
        requests[request].timerFired = false
        requests[request].interrupted = false
        requests[request].isSecondCall = false
    }

    mutating func line(owner: Int, refused: Bool) -> Int {
        let request = add(.line, owner, nil)
        if !refused {
            for other in requests.indices where requests[other].kind == .forms { supersede(other) }
            stop(for: .line)
        }
        if let earlier = latest[owner] {
            latest[owner] = nil
            supersede(earlier)
        }
        if refused {
            // It was never in line, so it restarts no pause.
            requests[request].status = .done("failed(argumentsDoNotFit)")
            return request
        }
        lines[0].append(request)
        latest[owner] = request
        advance()
        return request
    }

    mutating func forms(owner: Int) -> Int {
        let request = add(.forms, owner, nil)
        stop(for: .forms)
        if let earlier = latest[owner] {
            latest[owner] = nil
            supersede(earlier)
        }
        lines[0].append(request)
        latest[owner] = request
        advance()
        return request
    }

    /// Takes in that `window` asks; the outcome if it cannot.
    private mutating func begin(_ window: Window) -> String? {
        let asked = newest[window.owner] ?? [:]
        // A newer window to draw the curve ends every older one.
        if window.number < asked[.drawing] ?? 0 { return "superseded" }
        // A newer one for another purpose ends only older ones for the same.
        if window.number < asked[window.purpose] ?? 0 { return "superseded" }
        newest[window.owner, default: [:]][window.purpose] = window.number
        for other in requests.indices {
            guard let older = requests[other].window, older.owner == window.owner, older.number < window.number,
                window.purpose == .drawing || older.purpose == window.purpose
            else { continue }
            supersede(other)
        }
        return nil
    }

    mutating func curve(_ kind: Kind, in window: Window) -> Int {
        let request = add(kind, window.owner, window)
        if let refusal = begin(window) {
            // It was never in line, so it restarts no pause.
            requests[request].status = .done(refusal)
            return request
        }
        stop(for: kind)
        lines[Self.line(of: kind)].append(request)
        advance()
        return request
    }

    mutating func cancel(_ request: Int) {
        switch requests[request].status {
        case .waiting:
            leave(request)
            end(request, "cancelled")
        case .running: requests[request].cancelled = true
        case .pausing: end(request, "cancelled")
        case .done: break
        }
    }

    /// Whether the engine has been told to stop `request`, which it has.
    func isTold(_ request: Int) -> Bool {
        let asked = requests[request]
        switch asked.kind {
        case .line, .forms: return asked.cancelled || asked.superseded
        case .slow, .trace: return asked.cancelled || asked.superseded || asked.interrupted || asked.timerFired
        // Heights and points the engine has begun are left to end.
        case .heights, .points: return false
        }
    }

    /// The engine's call ends, with its answer or stopped.
    mutating func engineEnds(answered: Bool) {
        guard let request = running else { return }
        if requests[request].kind == .trace, answered, !requests[request].isSecondCall {
            requests[request].isSecondCall = true
            return
        }
        running = nil
        let asked = requests[request]
        let givesWay = asked.kind == .slow || asked.kind == .trace
        if asked.superseded {
            end(request, "superseded")
        } else if asked.cancelled {
            end(request, "cancelled")
        } else if givesWay, asked.interrupted {
            requests[request].stops += 1
            if requests[request].stops == Self.mostStops {
                end(request, "interrupted")
            } else {
                pause(request)
            }
        } else if givesWay, asked.timerFired, !answered {
            end(request, "outOfTime")
        } else {
            end(request, "ok")
        }
        advance()
    }
}
