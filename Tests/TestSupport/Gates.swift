/// Gates a test opens one at a time, each by its key, for the scripted
/// engine to wait at. A gate once opened stays open.
actor Gates<Key: Hashable & Sendable> {
    private var opened: Set<Key> = []
    private var waiting: [Key: [(id: Int, gate: CheckedContinuation<Bool, Never>)]] = [:]
    private var count = 0

    /// Waits until the gate for `key` is open, and gives `true`; or, if
    /// `cancellable`, gives `false` when the task is cancelled first.
    func wait(for key: Key, cancellable: Bool) async -> Bool {
        if opened.contains(key) { return true }
        count += 1
        let id = count
        guard cancellable else {
            return await withCheckedContinuation { waiting[key, default: []].append((id, $0)) }
        }
        return await withTaskCancellationHandler {
            await withCheckedContinuation { (gate: CheckedContinuation<Bool, Never>) in
                waiting[key, default: []].append((id, gate))
                if Task.isCancelled { leave(key, id) }
            }
        } onCancel: {
            Task { await self.leave(key, id) }
        }
    }

    func release(_ key: Key) {
        opened.insert(key)
        for waiter in waiting.removeValue(forKey: key) ?? [] { waiter.gate.resume(returning: true) }
    }

    private func leave(_ key: Key, _ id: Int) {
        guard let index = waiting[key]?.firstIndex(where: { $0.id == id }) else { return }
        waiting[key]?.remove(at: index).gate.resume(returning: false)
    }
}
