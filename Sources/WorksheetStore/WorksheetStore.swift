import Foundation
import Worksheet
import os

/// The worksheet saved in a folder of the app's own (`SavedFile`), in its
/// saved form (`SavedForm`).
///
/// Made at launch, it reads what was saved, as a signpost interval named
/// `Read worksheet`, before anything else is asked: `opening` is the
/// worksheet with its stored answers, or a new one. A file that cannot be
/// opened, as one damaged, cut short, hostile, or of a newer version, is
/// kept aside under a name no earlier kept file has, beside a new
/// worksheet, and `opening`'s sentence says so; if it cannot be kept aside,
/// nothing is saved, so it is never written over.
///
/// It saves off the caller's actor. Each change is saved once no newer one
/// has come for `delay` on the clock it is given, and `saveNow()` saves at
/// once, as when the app leaves the screen. A save that fails, as on a full
/// disk, leaves the file as it was, keeps the worksheet to save again at
/// the next change, and says so through `sentences()` until a save
/// succeeds.
public actor WorksheetStore: WorksheetSaving {
    /// How long after a change, with no newer one, the worksheet is saved.
    public static let delay: Duration = .seconds(1)

    /// What was read at launch.
    nonisolated public let opening: Opening
    private let file: SavedFile
    private let clock: any Clock<Duration>
    /// Whether the file may be written: not when a file that could not be
    /// opened could not be kept aside either.
    private let writes: Bool
    /// The worksheet to save, until it is saved.
    private var latest: Worksheet?
    private var waiting: Task<Void, Never>?
    private var sentence: String? {
        didSet { if sentence != oldValue { for watcher in watchers { watcher.yield(sentence) } } }
    }
    private var watchers: [AsyncStream<String?>.Continuation] = []
    private static let signposter = OSSignposter(subsystem: "com.mattogrady.operand", category: "launch")

    /// The store of the worksheet saved in `folder`, read now; each delay is
    /// measured on `clock`.
    public init(folder: URL, clock: any Clock<Duration>) {
        file = SavedFile(folder: folder)
        self.clock = clock
        let interval = Self.signposter.beginInterval("Read worksheet", id: Self.signposter.makeSignpostID())
        (opening, writes) = Self.open(file)
        Self.signposter.endInterval("Read worksheet", interval)
    }

    /// The folder of the app's own where its worksheet is saved. In a debug
    /// build it is the one `OPERAND_WORKSHEET_FOLDER` names in the app's
    /// environment, if any, so a test of touch starts on an empty worksheet
    /// and leaves the saved one as it is.
    public static var appFolder: URL {
        #if DEBUG
            if let path = ProcessInfo.processInfo.environment["OPERAND_WORKSHEET_FOLDER"] {
                return URL(filePath: path, directoryHint: .isDirectory)
            }
        #endif
        return URL.applicationSupportDirectory.appending(path: "Worksheet", directoryHint: .isDirectory)
    }

    public func changed(_ worksheet: Worksheet) {
        latest = worksheet
        waiting?.cancel()
        let clock = clock
        waiting = Task {
            do {
                try await clock.sleep(for: Self.delay)
            } catch {
                return
            }
            self.save()
        }
    }

    public func saveNow() {
        waiting?.cancel()
        save()
    }

    public func sentences() -> AsyncStream<String?> {
        let (stream, watcher) = AsyncStream<String?>.makeStream()
        watcher.yield(sentence)
        watchers.append(watcher)
        return stream
    }

    /// Writes the latest worksheet, if there is one to save.
    private func save() {
        guard writes, let worksheet = latest else { return }
        do {
            try file.write(try worksheet.saved())
            latest = nil
            sentence = nil
        } catch let refusal as SavedFormRefusal {
            sentence = refusal.sentence
        } catch {
            sentence = Self.notSaved
        }
    }

    /// What is said when a save fails.
    static let notSaved = "The worksheet could not be saved. It is saved again at the next change."

    /// The worksheet `file` holds, or a new one with what is said of the
    /// file, and whether the file may be written.
    private static func open(_ file: SavedFile) -> (Opening, writes: Bool) {
        let why: String
        do {
            guard let bytes = try file.read() else { return (.started, true) }
            return (Opening(try Worksheet(saved: bytes)), true)
        } catch let refusal as SavedFormRefusal {
            why = refusal.sentence
        } catch {
            why = "This worksheet's file cannot be read, so it is not opened."
        }
        do {
            let kept = try file.keep()
            return (Opening(.started, sentence: why + " It is kept as \u{201C}\(kept)\u{201D}."), true)
        } catch {
            return (Opening(.started, sentence: why + " It could not be kept aside, so nothing is saved."), false)
        }
    }
}
