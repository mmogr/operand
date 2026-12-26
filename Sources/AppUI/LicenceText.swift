import SwiftUI

/// A licence's words, set for a width other than the one its file was written
/// for. A file breaks its lines at some 75 characters, which a phone would break
/// again, so a line the file broke only for its width is joined to the next.
/// No word is left out, added or moved.
struct LicenceText: Equatable {
    enum Block: Equatable {
        /// A paragraph, with the line breaks that are its own.
        case words(String)
        /// Lines set in columns, as the file has them.
        case table(String)
        /// A row of dashes or the like, which is drawn as a rule.
        case rule
    }

    let blocks: [Block]

    init(_ text: String) {
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
        blocks = lines.split { $0.allSatisfy(\.isWhitespace) }.flatMap(Self.blocks)
    }

    /// What `lines`, which have no blank one among them, are drawn as.
    private static func blocks(_ lines: ArraySlice<Substring>) -> [Block] {
        if lines.contains(where: isInColumns) { return [.table(lines.joined(separator: "\n"))] }
        var blocks: [Block] = []
        var paragraph = ""
        var last = ""
        func end() {
            if !paragraph.isEmpty { blocks.append(.words(paragraph)) }
            (paragraph, last) = ("", "")
        }
        for line in lines.map({ $0.trimmingCharacters(in: .whitespaces) }) {
            if isRule(line) {
                end()
                blocks.append(.rule)
                continue
            }
            if !paragraph.isEmpty { paragraph += goesOn(last, with: line) ? " " : "\n" }
            paragraph += line
            last = line
        }
        end()
        return blocks
    }

    /// Whether the file broke `line` before `next` only for its width: with the
    /// next word it would have been wider than the narrowest file is. A line of
    /// its own, as a name in a list of them, is shorter, and an item of a list
    /// and a copyright notice each start on a line.
    private static func goesOn(_ line: String, with next: String) -> Bool {
        let word = next.prefix { $0 != " " }
        return line.count + 1 + word.count > 62 && !line.hasPrefix("Copyright") && !next.hasPrefix("Copyright")
            && !isAMark(word)
    }

    /// Whether `word` starts an item of a list, as `*`, `2.`, `(1)` and `a.` do.
    private static func isAMark(_ word: Substring) -> Bool {
        let name = word.trimmingCharacters(in: CharacterSet(charactersIn: "()."))
        return ["*", "-"].contains(word) || (name.count < word.count && (name.count == 1 || Int(name) != nil))
    }

    private static func isRule(_ line: String) -> Bool { line.count > 3 && line.allSatisfy("=-*".contains) }

    /// Whether `line` is one of a table: drawn with a frame, or with a gap in it
    /// wider than a sentence has.
    private static func isInColumns(_ line: Substring) -> Bool {
        let line = line.trimmingCharacters(in: .whitespaces)
        return line.hasPrefix("+--") || line.contains("   ")
    }
}
