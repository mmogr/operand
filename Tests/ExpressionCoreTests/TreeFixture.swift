import Foundation

/// The committed fixture of the encoded form, `fixtures/expression-trees.tsv`:
/// one case a line, its name, a tab, and the tree's encoded form, byte for
/// byte as the writer spells it. It is in `fixtures` and not `Tests` because
/// `scripts/check_boundaries.sh` holds every file in the folders the package
/// compiles to be Swift.
enum TreeFixture {
    struct Case {
        let name: String
        let bytes: [UInt8]
    }

    /// The bytes of a file in `fixtures`.
    static func bytes(of file: String) throws -> Data {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        return try Data(contentsOf: root.appendingPathComponent("fixtures").appendingPathComponent(file))
    }

    /// Every case, in the file's order. A line with no tab is a case with no
    /// bytes, which fails every test that reads it.
    static func cases() throws -> [Case] {
        let lines = try bytes(of: "expression-trees.tsv").split(separator: UInt8(ascii: "\n"))
        return lines.map { line in
            let parts = line.split(separator: UInt8(ascii: "\t"), maxSplits: 1, omittingEmptySubsequences: false)
            return Case(
                name: String(bytes: parts[0], encoding: .utf8) ?? "", bytes: parts.count == 2 ? Array(parts[1]) : [])
        }
    }

    /// FNV-1a over some bytes: enough to see that they changed.
    static func fingerprint(_ bytes: [UInt8]) -> UInt64 {
        bytes.reduce(0xcbf2_9ce4_8422_2325) { ($0 ^ UInt64($1)) &* 0x100_0000_01b3 }
    }
}
