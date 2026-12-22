import Foundation

/// The file a worksheet is saved in, in a folder of the app's own: read,
/// written so that a crash part way through never loses the last good file,
/// and kept aside under a name of its own when it cannot be opened. It names
/// files by path alone, so nothing it calls reaches past the folder.
///
/// A write puts the bytes in `stagingName` first, flushes them to the disk,
/// then renames that over `name`, which the file system does at once: until
/// the rename the last good file is there whole, and a staged file a crash
/// left is never read, and is written over by the next save.
struct SavedFile: Sendable {
    /// The file the worksheet is saved in.
    static let name = "Worksheet.json"
    /// Where a write puts the bytes before they replace the file.
    static let stagingName = "Worksheet.json.saving"

    let folder: URL

    var url: URL { folder.appending(path: Self.name, directoryHint: .notDirectory) }
    private var staging: URL { folder.appending(path: Self.stagingName, directoryHint: .notDirectory) }

    /// What the file holds, or `nil` if there is no file; throws when there
    /// is one that cannot be read.
    func read() throws(SavedFileError) -> [UInt8]? {
        guard FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) else { return nil }
        guard let data = FileManager.default.contents(atPath: url.path(percentEncoded: false)) else {
            throw .unreadable
        }
        return Array(data)
    }

    /// Replaces the file with `bytes`, or throws and leaves it as it was.
    func write(_ bytes: [UInt8]) throws(SavedFileError) {
        try stage(bytes)
        try commit()
    }

    /// Writes `bytes` to the staging file and flushes them to the disk: the
    /// first half of a write, which a crash may end after.
    func stage(_ bytes: [UInt8]) throws(SavedFileError) {
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try Data(bytes).write(to: staging)
            let handle = try FileHandle(forUpdating: staging)
            defer { try? handle.close() }
            try handle.synchronize()
        } catch {
            try? FileManager.default.removeItem(at: staging)
            throw .notWritten
        }
    }

    /// Renames the staging file over the file: the second half of a write.
    func commit() throws(SavedFileError) {
        let renamed = staging.withUnsafeFileSystemRepresentation { source in
            url.withUnsafeFileSystemRepresentation { target in
                guard let source, let target else { return false }
                return rename(source, target) == 0
            }
        }
        guard renamed else { throw .notWritten }
    }

    /// Moves the file aside, under the first of `keptName(_:)`'s names that
    /// no file in the folder has, and gives that name. A kept file is never
    /// written over: a move to a name that is taken fails, and the next
    /// name is tried.
    func keep() throws(SavedFileError) -> String {
        for count in 1...Self.mostKept {
            let name = Self.keptName(count)
            let kept = folder.appending(path: name, directoryHint: .notDirectory)
            guard !FileManager.default.fileExists(atPath: kept.path(percentEncoded: false)) else { continue }
            do {
                try FileManager.default.moveItem(at: url, to: kept)
                return name
            } catch CocoaError.fileWriteFileExists {
                continue
            } catch {
                throw .notKept
            }
        }
        throw .notKept
    }

    /// The most files kept aside in one folder.
    static let mostKept = 10_000

    /// The name of the `count`th file kept aside, counting from one:
    /// "Worksheet (not opened).json", then "Worksheet (not opened 2).json",
    /// and so on.
    static func keptName(_ count: Int) -> String {
        count == 1 ? "Worksheet (not opened).json" : "Worksheet (not opened \(count)).json"
    }
}

/// Why the saved file was not read, written or kept aside.
enum SavedFileError: Error, Hashable, Sendable {
    /// There is a file, and it cannot be read.
    case unreadable
    /// The bytes did not reach the file, as when the disk is full; the file
    /// is as it was.
    case notWritten
    /// The file could not be moved aside.
    case notKept
}
