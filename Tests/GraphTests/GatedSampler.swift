import EngineInterface

/// A sampler that holds each call until the test lets one go, as a slow
/// engine would, and gives a level curve whose height is how many samplings
/// it had begun when it was asked.
actor GatedSampler {
    /// The first x of each sampling begun: its window's near edge.
    private(set) var begun: [Double] = []
    private(set) var cancelled = 0
    private var isOpen = false
    private var waiting: [CheckedContinuation<Void, Never>] = []

    func heights(at points: [Double]) async throws(EngineError) -> [Double?] {
        begun.append(points[0])
        let height = Double(begun.count)
        if !isOpen { await withCheckedContinuation { waiting.append($0) } }
        guard !Task.isCancelled else {
            cancelled += 1
            throw .cancelled
        }
        return points.map { _ in height }
    }

    /// Ends the call that has waited longest.
    func release() {
        if !waiting.isEmpty { waiting.removeFirst().resume() }
    }

    /// Ends every call, and holds none after.
    func open() {
        isOpen = true
        while !waiting.isEmpty { waiting.removeFirst().resume() }
    }

    /// Waits until `count` calls have been made.
    func hasBegun(_ count: Int) async {
        while begun.count < count { await Task.yield() }
    }
}
