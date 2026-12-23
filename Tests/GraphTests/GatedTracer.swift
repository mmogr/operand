import EngineInterface
import ExpressionCore
import Plotting

@testable import Graph

/// Gives heights as the engine would, holding each question until the test
/// answers it. A question is written as the number it is about.
actor GatedTracer {
    private(set) var asked: [String] = []
    private(set) var stopped: [String] = []
    private var waiting: [String: CheckedContinuation<TracedHeight?, Never>] = [:]

    func height(at question: TraceReader.Question) async throws(EngineError) -> TracedHeight {
        let number = question.across.text
        asked.append(number)
        let height = await withTaskCancellationHandler {
            await withCheckedContinuation { waiting[number] = $0 }
        } onCancel: {
            Task { await self.stop(number) }
        }
        guard let height else { throw .cancelled }
        return height
    }

    private func stop(_ number: String) {
        guard let held = waiting.removeValue(forKey: number) else { return }
        stopped.append(number)
        held.resume(returning: nil)
    }

    /// Answers the question about `number`, once it is asked.
    func answer(_ number: String, with height: TracedHeight) async {
        while waiting[number] == nil, !Task.isCancelled { await Task.yield() }
        waiting.removeValue(forKey: number)?.resume(returning: height)
    }

    func hasAsked(_ count: Int) async {
        while asked.count < count, !Task.isCancelled { await Task.yield() }
    }

    func hasStopped(_ count: Int) async {
        while stopped.count < count, !Task.isCancelled { await Task.yield() }
    }

    static func value(_ digits: String, isApproximate: Bool = false) throws -> TracedHeight {
        let number = Structure.whole(WholeNumber(digits: digits)!)
        return .value(DecimalForm(try number.exactValue()), isApproximate: isApproximate)
    }
}
