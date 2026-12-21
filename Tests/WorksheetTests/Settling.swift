import Worksheet

/// Taking the engine's replies in, as whoever holds the worksheet does.
enum Settling {
    /// The history once every reply to what its present worksheet asks,
    /// and to what its lines then ask, is taken in, in the order asked.
    static func settle(_ history: History, _ recalculation: Recalculation) async -> History {
        var history = history
        var pending = await recalculation.follow(history.present)
        while !pending.isEmpty {
            let next = pending.removeFirst()
            if let reply = await recalculation.answer(to: next) {
                history = history.answering(next.line, next.request, with: reply)
            }
            pending += await recalculation.follow(history.present)
        }
        return history
    }
}
