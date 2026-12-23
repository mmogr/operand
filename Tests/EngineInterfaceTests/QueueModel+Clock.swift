/// What the model does as the clock moves, and where the order of what it wakes
/// is not promised.
extension QueueModel {
    mutating func clock(_ duration: Duration) {
        moves += 1
        raced = []
        if let running, hasLimit(running) {
            requests[running].elapsed += duration
            if requests[running].elapsed >= Self.limit {
                requests[running].timerFired = true
            }
        }
        var due: [Int] = []
        for request in requests.indices
        where requests[request].status == .pausing && isQuiet(for: requests[request].kind) {
            requests[request].pauseLeft -= duration
            if requests[request].pauseLeft <= .zero { due.append(request) }
        }
        for request in due {
            requests[request].status = .waiting
            requests[request].batch = -moves
            lines[Self.line(of: requests[request].kind)].append(request)
        }
        // A trace asked again stops the slow points asked again beside it.
        if due.contains(where: { requests[$0].kind == .trace }) {
            raced = Set(due.filter { requests[$0].kind == .slow })
            stop(for: .trace)
        }
        advance()
    }

    /// Whether `request`, which the engine has, still has a limit to reach.
    private func hasLimit(_ request: Int) -> Bool {
        (requests[request].kind == .slow || requests[request].kind == .trace) && !requests[request].timerFired
    }

    /// The sleeps on the clock: the limit of what gives way and the engine has,
    /// and each pause that has something to count from.
    var sleepers: Int {
        requests.count { $0.status == .pausing && isQuiet(for: $0.kind) }
            + (running.map(hasLimit) == true ? 1 : 0)
    }

    /// If the engine has `key` and the model another asked again by the same
    /// move of the clock, either order is right: takes the engine's.
    mutating func reconcile(with key: Int) {
        guard let running, running != key, requests.indices.contains(key), requests[running].batch < 0 else { return }
        let line = Self.line(of: requests[running].kind)
        if requests[key].kind == requests[running].kind, requests[key].batch == requests[running].batch,
            let place = lines[line].firstIndex(of: key)
        {
            lines[line][place] = running
            requests[running].status = .waiting
            run(key)
        } else if requests[running].kind == .trace, raced.contains(key) {
            // The slow points were in the engine before the trace was in line,
            // and are told to stop.
            lines[line].insert(running, at: 0)
            requests[running].status = .waiting
            raced = []
            wasTrace.last = wasTrace.before
            run(key)
            requests[key].interrupted = true
        }
    }
}
