import EngineInterface
import Plotting

/// Holds a sampler after its first call until the test releases it.
actor Hold {
    private var calls = 0
    private var isReleased = false
    private var held: CheckedContinuation<Void, Never>?
    private var watcher: CheckedContinuation<Void, Never>?

    /// `sampler`, whose calls after the first wait for `release`.
    nonisolated func afterTheFirstCall(of sampler: @escaping PointSampler) -> PointSampler {
        { points throws(EngineError) in
            await self.pass()
            return try await sampler(points)
        }
    }

    private func pass() async {
        calls += 1
        guard calls == 2, !isReleased else { return }
        await withCheckedContinuation { gate in
            held = gate
            watcher?.resume()
            watcher = nil
        }
    }

    /// Returns once the second call is held.
    func reached() async {
        guard held == nil else { return }
        await withCheckedContinuation { watcher = $0 }
    }

    func release() {
        isReleased = true
        held?.resume()
        held = nil
    }
}
