import EngineInterface
import ExpressionCore

/// Works out what each line of a worksheet waits for: by the native
/// arithmetic, on a task of its own, where the line is of its shape and a
/// line typed; otherwise by asking the engine through its queue.
///
/// Whoever holds the worksheet calls `follow(_:)` after every change and
/// after every answer, whether `Worksheet.answering(_:_:with:)` took it in
/// or set it aside, and awaits each piece of work it starts with
/// `answer(to:)`. Taking an answer in makes the lines below that waited
/// for it wait on their own questions, which following again starts. So a
/// change is worked out down its dependants in order, each line started
/// once what it uses has its value.
///
/// `follow(_:)` does its bookkeeping without waiting, so two calls never
/// interleave: the later one is what each line was last started on, even
/// if it follows an older worksheet, so a holder that follows from more
/// than one task follows its latest worksheet once they have ended. A line
/// started on something new has what it was started on before cancelled,
/// and is its own owner in the engine's queue (`RequestOwner`), so its
/// newer request supersedes the older and the engine stops that before it
/// takes the next. Requests reach the queue in the order they were
/// started. Native working out stops between one step and the next once
/// it is cancelled. An answer that comes anyway is set aside by
/// `answering`, which takes only the answer to what a line waits for now,
/// and following again starts what the line does wait for. Work that ends
/// with no answer while its line still waits for it, as when the task
/// awaiting it is cancelled, is forgotten, so the line is started again the
/// next time the worksheet is followed.
///
/// While a slider moves, `follow(_:whileSliding:)` leaves the engine to the
/// curves: a request for a line goes ahead of a curve in the queue, so one
/// for each value passed would keep the curves waiting. What a line was
/// started on for a value passed is cancelled, and only what the curves are
/// worked out from is started, and that only by the native arithmetic. What
/// that leaves to the engine is started again once the slider has stopped.
public actor Recalculation {
    private let queue: EngineQueue
    /// What each line was last started on, while it waits for that.
    private var asked: [LineID: Asked] = [:]
    private var tickets = 0
    /// The lines whose work ended with no answer while a slider moved.
    private var leftUnanswered: Set<LineID> = []
    /// The latest request put to the queue, which the next waits for, so
    /// requests reach the queue in the order they were started.
    private var lastSubmitted: Task<Calculation, Never>?

    public init(_ queue: EngineQueue) {
        self.queue = queue
    }

    /// Starts on what each line of `worksheet` waits for that it has not
    /// been started on, in reading order, and cancels what each other line
    /// was started on. Gives the work it started. While a slider moves, only
    /// what the native arithmetic can give the curves is started.
    public func follow(_ worksheet: Worksheet, whileSliding isSliding: Bool = false) -> [Asked] {
        if !isSliding {
            for line in leftUnanswered { asked[line] = nil }
            leftUnanswered = []
        }
        let asking = worksheet.asking
        let waits = Dictionary(uniqueKeysWithValues: asking.map { ($0.line, $0.request) })
        for (line, earlier) in asked where waits[line] != earlier.request {
            earlier.work.cancel()
            asked[line] = nil
            leftUnanswered.remove(line)
        }
        let drawnFrom = isSliding ? worksheet.linesDrawnFrom : []
        let typed = Set(worksheet.sections.flatMap(\.lines).filter { $0.origin == nil }.map(\.id))
        var made: [Asked] = []
        for (line, request) in asking where asked[line] == nil {
            let work: Asked.Work
            let isNative = typed.contains(line) && request.isNative
            guard !isSliding || (isNative && drawnFrom.contains(line)) else { continue }
            if isNative {
                let queue = isSliding ? nil : queue
                work = .native(Task.detached { await Self.native(request, line, queue) })
            } else {
                work = .engine(submit(request, for: line))
            }
            tickets += 1
            let new = Asked(line: line, request: request, work: work, ticket: tickets, isWhileSliding: isSliding)
            asked[line] = new
            made.append(new)
        }
        return made
    }

    /// The answer to `asked`, or `nil` if it was cancelled or superseded
    /// before it had one. Work that ends with no answer is forgotten, unless
    /// the line has since been started on something else, or, for work
    /// started while a slider moved, until it has stopped.
    public func answer(to asked: Asked) async -> Answer? {
        let answer = await asked.answer
        guard answer == nil, self.asked[asked.line]?.ticket == asked.ticket else { return answer }
        if asked.isWhileSliding { leftUnanswered.insert(asked.line) } else { self.asked[asked.line] = nil }
        return answer
    }

    /// The engine's reply to `request`, the other forms of the line
    /// `line`'s result (`LineState.formsToAsk`), put to the queue in the
    /// order requests were started and with the line as its owner, so a
    /// newer request for the line supersedes it; `nil` if it has none, as
    /// when it is superseded, cancelled or fails.
    public func forms(_ request: FormsRequest, for line: LineID) async -> EngineResult? {
        let (queue, previous) = (queue, lastSubmitted)
        let submitted = Task {
            _ = await previous?.value
            return await queue.submit(request, for: RequestOwner(line.value))
        }
        lastSubmitted = submitted
        return try? await submitted.value.result
    }

    /// Puts `request` to the queue for `line`, once every request started
    /// before it has been put.
    private func submit(_ request: EngineRequest, for line: LineID) -> Task<Calculation, Never> {
        let (queue, previous) = (queue, lastSubmitted)
        let submitted = Task {
            _ = await previous?.value
            return await queue.submit(request, for: RequestOwner(line.value))
        }
        lastSubmitted = submitted
        return submitted
    }

    /// The native arithmetic's answer to `request`, worked out on this
    /// task and stopped between steps once it is cancelled; or the engine's,
    /// when the native arithmetic leaves it to the engine, as for a power
    /// whose exponent is not whole. `nil` once cancelled, or when it is left
    /// to the engine and there is no `queue`.
    private static func native(_ request: EngineRequest, _ line: LineID, _ queue: EngineQueue?) async -> Answer? {
        do throws(ArithmeticRefusal) {
            return .number(try request.expression.exactValue(stoppingWhen: { Task.isCancelled }))
        } catch .divisionByZero {
            return .divisionByZero
        } catch .tooLarge {
            return .tooLarge
        } catch .needsEngine {
            guard let queue, !Task.isCancelled else { return nil }
            return await Asked.answer(of: await queue.submit(request, for: RequestOwner(line.value)))
        } catch {
            return nil
        }
    }
}

/// What was started for a line: the native arithmetic, or a request to the
/// engine.
public struct Asked: Sendable {
    public let line: LineID
    public let request: EngineRequest
    let work: Work
    /// Which this is, of everything the recalculation started.
    let ticket: Int
    /// Whether it was started while a slider moved.
    let isWhileSliding: Bool

    enum Work: Sendable {
        case native(Task<Answer?, Never>)
        /// The request, once it is put to the queue.
        case engine(Task<Calculation, Never>)

        func cancel() {
            switch self {
            case .native(let task): task.cancel()
            case .engine(let submitted): Task { await submitted.value.cancel() }
            }
        }
    }

    /// The answer, or `nil` if it was cancelled or superseded before it had
    /// one.
    var answer: Answer? {
        get async {
            switch work {
            case .native(let task):
                return await withTaskCancellationHandler {
                    await task.value
                } onCancel: {
                    task.cancel()
                }
            case .engine(let submitted): return await Self.answer(of: await submitted.value)
            }
        }
    }

    /// The engine's answer to `calculation`, or `nil` if it has none.
    static func answer(of calculation: Calculation) async -> Answer? {
        do throws(EngineError) {
            return .result(try await calculation.result)
        } catch .failed(let sentence) {
            return .failed(sentence)
        } catch {
            return nil
        }
    }
}
