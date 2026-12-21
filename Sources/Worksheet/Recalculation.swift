import EngineInterface
import ExpressionCore

/// Works out what each line of a worksheet waits for: by the native
/// arithmetic, off the caller's thread, where the line is of its shape, and
/// otherwise by asking the engine through its queue.
///
/// Whoever holds the worksheet calls `follow(_:)` after every change, awaits
/// each request it starts with `answer(to:)`, and follows again after taking
/// each answer in with `Worksheet.answering(_:_:with:)`, which works out the
/// lines below that waited for it; following again starts those. So a
/// change is worked out down its dependants in order, each line started
/// once what it uses has its value.
///
/// Each line is its own owner in the engine's queue (`RequestOwner`), so a
/// line asked something new supersedes what it asked before, and the engine
/// stops that request before it takes the next. A line that no longer
/// waits, removed or answered or changed, has its request cancelled. An
/// answer that comes anyway is set aside by `answering`, which takes only
/// the answer to what a line waits for now. A request that ends with no
/// answer while its line still waits for it, as when the task awaiting it
/// is cancelled, is forgotten, so the line is started again the next time
/// the worksheet is followed.
public actor Recalculation {
    private let queue: EngineQueue
    /// What each line was last started on, while it waits for that.
    private var asked: [LineID: Asked] = [:]
    private var tickets = 0

    public init(_ queue: EngineQueue) {
        self.queue = queue
    }

    /// Starts on what each line of `worksheet` waits for that it has not
    /// been started on, in reading order, and cancels what each other line
    /// was started on. Gives the requests it started.
    public func follow(_ worksheet: Worksheet) async -> [Asked] {
        let asking = worksheet.asking
        let waits = Dictionary(uniqueKeysWithValues: asking.map { ($0.line, $0.request) })
        for (line, earlier) in asked where waits[line] != earlier.request {
            earlier.work.cancel()
            asked[line] = nil
        }
        var made: [Asked] = []
        for (line, request) in asking where asked[line] == nil {
            let work: Asked.Work
            if request.operation == .simplify, request.arguments.isEmpty, request.expression.isNativeShaped {
                let queue = queue
                work = .native(Task { await Self.native(request, line, queue) })
            } else {
                work = .engine(await queue.submit(request, for: RequestOwner(line.value)))
            }
            tickets += 1
            let new = Asked(line: line, request: request, work: work, ticket: tickets)
            asked[line] = new
            made.append(new)
        }
        return made
    }

    /// The answer to `asked`, or `nil` if it was cancelled or superseded
    /// before it had one. A request that ends with no answer is forgotten,
    /// unless the line has since been started on something else.
    public func answer(to asked: Asked) async -> Answer? {
        let answer = await asked.answer
        if answer == nil, self.asked[asked.line]?.ticket == asked.ticket { self.asked[asked.line] = nil }
        return answer
    }

    /// The native arithmetic's answer to `request`, worked out on a task of
    /// its own; or the engine's, when the native arithmetic leaves it to the
    /// engine, as for a power whose exponent is not whole.
    private static func native(_ request: EngineRequest, _ line: LineID, _ queue: EngineQueue) async -> Answer? {
        let working = Task.detached { () -> Answer? in
            do throws(ArithmeticRefusal) {
                return .number(try request.expression.exactValue())
            } catch .divisionByZero {
                return .divisionByZero
            } catch .tooLarge {
                return .tooLarge
            } catch {
                return nil
            }
        }
        let worked = await withTaskCancellationHandler {
            await working.value
        } onCancel: {
            working.cancel()
        }
        guard !Task.isCancelled else { return nil }
        if let worked { return worked }
        return await Asked.answer(of: await queue.submit(request, for: RequestOwner(line.value)))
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

    enum Work: Sendable {
        case native(Task<Answer?, Never>)
        case engine(Calculation)

        func cancel() {
            switch self {
            case .native(let task): task.cancel()
            case .engine(let calculation): calculation.cancel()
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
            case .engine(let calculation): return await Self.answer(of: calculation)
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
