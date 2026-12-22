import ExpressionCore

/// What the app opens at launch: the worksheet it saved last, read with
/// its stored answers and nothing worked out (`Worksheet.init(saved:)`), or
/// a new one, with the sentence said about the file when there is one, as
/// that it could not be opened and was kept.
public struct Opening: Sendable {
    public let worksheet: Worksheet
    /// What is said about the saved file, or `nil`.
    public let sentence: String?

    public init(_ worksheet: Worksheet, sentence: String? = nil) {
        self.worksheet = worksheet
        self.sentence = sentence
    }

    /// A worksheet of one empty line, with nothing said.
    public static let started = Opening(.started)
}

extension Worksheet {
    /// A worksheet of one empty line, the one a new worksheet starts as.
    public static var started: Worksheet {
        let start = Worksheet()
        return (try? start.applying(.insertLine(.empty, origin: nil, section: start.sections[0].id, index: 0)))
            ?? start
    }
}

/// Where the worksheet is kept between launches. Whoever holds the
/// worksheet tells it of every change, and it saves the latest soon after,
/// off the caller's actor; what it says when a save fails, and `nil` once
/// one has succeeded, comes through `sentences()`.
public protocol WorksheetSaving: Sendable {
    /// Takes `worksheet` as the one to save, once no newer one has come for
    /// a moment.
    func changed(_ worksheet: Worksheet) async

    /// Saves the latest worksheet it was given now, if it is not saved.
    func saveNow() async

    /// What is said about saving now, then at each change: a sentence when
    /// a save failed, `nil` when the last succeeded or none was tried.
    func sentences() async -> AsyncStream<String?>
}
