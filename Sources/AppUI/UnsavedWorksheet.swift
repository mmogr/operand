import Worksheet

/// Where a build or a test with nowhere to save keeps its worksheet:
/// nowhere. Nothing is saved, and nothing is said of it.
struct UnsavedWorksheet: WorksheetSaving {
    func changed(_ worksheet: Worksheet) {}

    func saveNow() {}

    func sentences() -> AsyncStream<String?> {
        AsyncStream { sentences in
            sentences.yield(nil)
            sentences.finish()
        }
    }
}
