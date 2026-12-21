import Foundation

/// A file committed to the repository, read by a test.
public enum CommittedFile {
    /// The bytes of the file at `path`, from the root of the repository.
    public static func bytes(_ path: String) throws -> [UInt8] {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        return Array(try Data(contentsOf: root.appendingPathComponent(path)))
    }
}
