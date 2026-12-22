import Testing

@testable import Worksheet

/// A store that keeps the worksheet's saved form in memory, as the app's
/// keeps it in a file, and saves each change at once: what it holds is what
/// the next launch opens.
actor MemoryStore: WorksheetSaving {
    /// The saved form of the latest worksheet it was given.
    private(set) var bytes: [UInt8]?
    /// How many times `saveNow()` was called.
    private(set) var savedNow = 0
    private var watchers: [AsyncStream<String?>.Continuation] = []

    func changed(_ worksheet: Worksheet) {
        bytes = try? worksheet.saved()
    }

    func saveNow() {
        savedNow += 1
    }

    func sentences() -> AsyncStream<String?> {
        let (stream, watcher) = AsyncStream<String?>.makeStream()
        watcher.yield(nil)
        watchers.append(watcher)
        return stream
    }

    /// Says `sentence` about saving, once something follows what it says.
    func say(_ sentence: String?) async {
        while watchers.isEmpty { await Task.yield() }
        for watcher in watchers { watcher.yield(sentence) }
    }

    /// What the next launch opens: what it holds, read again.
    func opening() throws -> Opening {
        Opening(try Worksheet(saved: try #require(bytes)))
    }
}
