import EngineInterface
import TestSupport

@testable import Worksheet

/// Taking answers in, as whoever holds the worksheet does.
enum Settling {
    /// The history once every answer to what its present worksheet asks,
    /// and to what its lines then ask, is taken in, in the order asked.
    static func settle(_ history: History, _ recalculation: Recalculation) async -> History {
        var history = history
        var pending = await recalculation.follow(history.present)
        while !pending.isEmpty {
            let next = pending.removeFirst()
            if let answer = await recalculation.answer(to: next) {
                history = history.answering(next.line, next.request, with: answer)
            }
            pending += await recalculation.follow(history.present)
        }
        return history
    }

    /// The worksheet once the recalculation has worked out each line the
    /// native arithmetic answers, and those it then reaches; a line that
    /// asks the engine is left waiting.
    static func natively(_ worksheet: Worksheet) async -> Worksheet {
        let recalculation = Recalculation(EngineQueue(ScriptedEngine()))
        var worksheet = worksheet
        var pending = await recalculation.follow(worksheet).filter(\.request.isNative)
        while !pending.isEmpty {
            let next = pending.removeFirst()
            if let answer = await recalculation.answer(to: next) {
                worksheet = worksheet.answering(next.line, next.request, with: answer)
            }
            pending += await recalculation.follow(worksheet).filter(\.request.isNative)
        }
        return worksheet
    }
}

extension Worksheet {
    /// The worksheet once the native arithmetic has worked out what it can.
    var settled: Worksheet {
        get async { await Settling.natively(self) }
    }
}
