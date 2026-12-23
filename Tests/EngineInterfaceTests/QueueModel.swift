/// What the queue's doc comments and docs/what-is-true-today.md promise,
/// written as a model apart from the queue's code: which request the engine
/// has, who waits in which line, who has an answer and which.
struct QueueModel {
    enum Kind: String { case line, forms, heights, points, slow }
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
        let marking: Bool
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
        var elapsed = Duration.zero
        var pauseLeft = Duration.zero
        /// Slow points asked again by the same move of the clock may be in
        /// either order.
        var batch = 0
    }

    static let limit = Duration.seconds(1)
    static let pause = Duration.milliseconds(250)
    static let mostStops = 3

    var requests: [Request] = []
    /// Results and other forms, heights, points, slow points.
    var lines: [[Int]] = [[], [], [], []]
    var running: Int?
    var latest: [Int: Int] = [:]
    /// Each curve's newest window that has asked, to draw it (`false`) and to mark asked.
    var newest: [Int: [Bool: Int]] = [:]
    var moves = 0

    private mutating func add(_ kind: Kind, _ owner: Int, _ window: Window?) -> Int {
        requests.append(Request(kind: kind, owner: owner, window: window))
        requests[requests.count - 1].batch = requests.count
        return requests.count - 1
    }

    private func stopsSlowPoints(_ request: Request) -> Bool {
        request.kind == .line || request.kind == .forms || request.kind == .heights
    }

    /// Whether none of those that stop slow points is in line or in the engine.
    private var isQuiet: Bool {
        !requests.contains { stopsSlowPoints($0) && ($0.status == .waiting || $0.status == .running) }
    }

    /// Each pause counts from the end of the last request that stops them.
    private mutating func restartPauses() {
        for request in requests.indices where requests[request].status == .pausing {
            requests[request].pauseLeft = Self.pause
        }
    }

    private mutating func end(_ request: Int, _ outcome: String) {
        requests[request].status = .done(outcome)
        if stopsSlowPoints(requests[request]) { restartPauses() }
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

    private mutating func stopSlow() {
        if let running, requests[running].kind == .slow {
            requests[running].interrupted = true
        }
        // One that waits is taken out of line, and has spent no try.
        for request in lines[3] {
            requests[request].status = .pausing
            requests[request].pauseLeft = Self.pause
        }
        lines[3] = []
    }

    private mutating func advance() {
        guard running == nil, let line = lines.firstIndex(where: { !$0.isEmpty }) else { return }
        let next = lines[line].removeFirst()
        running = next
        requests[next].status = .running
        requests[next].elapsed = .zero
        requests[next].timerFired = false
        requests[next].interrupted = false
    }

    mutating func line(owner: Int, refused: Bool) -> Int {
        let request = add(.line, owner, nil)
        if !refused {
            for other in requests.indices where requests[other].kind == .forms { supersede(other) }
            stopSlow()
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
        stopSlow()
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
        if window.number < asked[false] ?? 0 { return "superseded" }
        // A newer one to mark it ends only older ones to mark asked.
        if window.marking, window.number < asked[true] ?? 0 { return "superseded" }
        newest[window.owner, default: [:]][window.marking] = window.number
        for other in requests.indices {
            guard let older = requests[other].window, older.owner == window.owner, older.number < window.number,
                !window.marking || older.marking
            else { continue }
            supersede(other)
        }
        return nil
    }

    mutating func curve(_ kind: Kind, in window: Window) -> Int {
        let request = add(kind, window.owner, window)
        if let refusal = begin(window) {
            end(request, refusal)
            return request
        }
        if kind == .heights { stopSlow() }
        lines[kind == .heights ? 1 : kind == .points ? 2 : 3].append(request)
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
        case .slow: return asked.cancelled || asked.superseded || asked.interrupted || asked.timerFired
        // Heights and points the engine has begun are left to end.
        case .heights, .points: return false
        }
    }

    /// The engine's call ends, with its answer or stopped.
    mutating func engineEnds(answered: Bool) {
        guard let request = running else { return }
        running = nil
        let asked = requests[request]
        if asked.superseded {
            end(request, "superseded")
        } else if asked.cancelled {
            end(request, "cancelled")
        } else if asked.kind == .slow, asked.interrupted {
            requests[request].stops += 1
            if requests[request].stops == Self.mostStops {
                end(request, "interrupted")
            } else {
                requests[request].status = .pausing
                requests[request].pauseLeft = Self.pause
            }
        } else if asked.kind == .slow, asked.timerFired, !answered {
            end(request, "outOfTime")
        } else {
            end(request, "ok")
        }
        advance()
    }

    mutating func clock(_ duration: Duration) {
        moves += 1
        if let running, requests[running].kind == .slow, !requests[running].timerFired {
            requests[running].elapsed += duration
            if requests[running].elapsed >= Self.limit {
                requests[running].timerFired = true
            }
        }
        for request in requests.indices where requests[request].status == .pausing && isQuiet {
            requests[request].pauseLeft -= duration
            guard requests[request].pauseLeft <= .zero else { continue }
            requests[request].status = .waiting
            requests[request].batch = -moves
            lines[3].append(request)
        }
        advance()
    }

    /// The sleeps on the clock: the limit of slow points the engine has, and
    /// each pause that has something to count from.
    var sleepers: Int {
        var count = isQuiet ? requests.count { $0.status == .pausing } : 0
        if let running, requests[running].kind == .slow, !requests[running].timerFired { count += 1 }
        return count
    }

    /// If the engine has `key` and the model another of the same batch of slow
    /// points asked again, either order is right: takes the engine's.
    mutating func reconcile(with key: Int) {
        guard let running, running != key, requests.indices.contains(key), requests[running].kind == .slow,
            requests[key].kind == .slow, requests[key].batch == requests[running].batch,
            requests[running].batch < 0, let place = lines[3].firstIndex(of: key)
        else { return }
        lines[3][place] = running
        requests[running].status = .waiting
        requests[key].status = .running
        requests[key].elapsed = .zero
        requests[key].timerFired = false
        requests[key].interrupted = false
        self.running = key
    }
}
