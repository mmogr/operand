import EngineInterface

/// Asks the engine, through its queue, what each line of a worksheet waits
/// for, and nothing else.
///
/// Whoever holds the worksheet calls `follow(_:)` after every change, awaits
/// each request it asks with `reply(to:)`, and follows again after taking
/// each reply in with `Worksheet.answering(_:_:with:)`, which
/// works out the lines below that waited for it; following again asks for
/// those. So a change is worked out down its dependants in order, each line
/// asked once what it uses has its value.
///
/// Each line is its own owner in the queue (`RequestOwner`), so a line
/// asked something new supersedes what it asked before, and the engine
/// stops that request before it takes the next. A line that no longer
/// waits, removed or answered or changed to need no engine, has its request
/// cancelled. A reply that comes anyway is set aside by `answering`, which
/// takes only the reply to what a line waits for now. A request that ends
/// with no reply while its line still waits for it, as when the task
/// awaiting it is cancelled, is forgotten, so the line is asked again the
/// next time the worksheet is followed.
public actor Recalculation {
    private let queue: EngineQueue
    /// What each line was last asked, while it waits for that.
    private var asked: [LineID: Asked] = [:]
    private var tickets = 0

    public init(_ queue: EngineQueue) {
        self.queue = queue
    }

    /// Asks the engine what each line of `worksheet` waits for that it has
    /// not been asked, in reading order, and cancels what each other line
    /// was asked. Gives the requests it asked.
    public func follow(_ worksheet: Worksheet) async -> [Asked] {
        let asking = worksheet.asking
        let waits = Dictionary(uniqueKeysWithValues: asking.map { ($0.line, $0.request) })
        for (line, earlier) in asked where waits[line] != earlier.request {
            earlier.calculation.cancel()
            asked[line] = nil
        }
        var made: [Asked] = []
        for (line, request) in asking where asked[line] == nil {
            let calculation = await queue.submit(request, for: RequestOwner(line.value))
            tickets += 1
            let new = Asked(line: line, request: request, calculation: calculation, ticket: tickets)
            asked[line] = new
            made.append(new)
        }
        return made
    }

    /// The engine's reply to `asked`, or `nil` if the request was cancelled
    /// or superseded before it had one. A request that ends with no reply is
    /// forgotten, unless the line has since been asked something else.
    public func reply(to asked: Asked) async -> EngineReply? {
        let reply = await asked.reply
        if reply == nil, self.asked[asked.line]?.ticket == asked.ticket { self.asked[asked.line] = nil }
        return reply
    }
}

/// A request the engine was asked for a line.
public struct Asked: Sendable {
    public let line: LineID
    public let request: EngineRequest
    let calculation: Calculation
    /// Which request this is, of every request the recalculation asked.
    let ticket: Int

    /// The engine's reply, or `nil` if the request was cancelled or
    /// superseded before it had one.
    var reply: EngineReply? {
        get async {
            do throws(EngineError) {
                return .result(try await calculation.result)
            } catch .failed(let sentence) {
                return .failed(sentence)
            } catch {
                return nil
            }
        }
    }
}
