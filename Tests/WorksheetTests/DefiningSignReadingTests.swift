import ExpressionCore
import TestSupport
import Testing

@testable import Worksheet

/// What a line reads as once an edit has settled its sign, beside what its
/// tree reads as with the sign as typed. The two are the same but for the lines
/// listed here, each a function's definition by `=`: a line that comes to
/// differ and is not listed is a change to what is read.
struct DefiningSignReadingTests {
    private static let above = [[], ["f(x):x^2"]]

    /// What `tree` reads as with `names`, or why it does not.
    private static func outcome(_ tree: ExpressionTree, _ names: [Name: NameMeaning]) throws -> String {
        do { return SavedExample.text(try tree.read(with: names).encoded()) } catch let refusal as ReadingRefusal {
            return "refused \(refusal.reason)"
        }
    }

    /// The rows of `fixtures/reading.tsv` that read otherwise, or whose tree
    /// is another, once each is an edit of an empty line below `above`.
    private static func rowsThatDiffer(below above: [String]) throws -> [String] {
        let text = SavedExample.text(try CommittedFile.bytes("fixtures/reading.tsv"))
        let rows = text.split(separator: "\n").map { $0.split(separator: "\t", omittingEmptySubsequences: false)[2] }
        #expect(rows.count == 459)
        let worksheet = try Worksheet().pressing(above + [""])
        let line = try #require(worksheet.lines.last)
        return try rows.map(String.init).filter { row in
            let tree = try TreeNotation.tree(row)
            let edited = try #require(try worksheet.applying(.editLine(line.id, tree)).lines.last)
            let isRead = try outcome(tree, line.names) == outcome(edited.expression, edited.names)
            return !isRead || edited.expression != tree
        }
    }

    @Test func everyRowOfTheReadingFixtureReadsAsBeforeOnceEditedButADefinition() throws {
        for above in Self.above { #expect(try Self.rowsThatDiffer(below: above) == ["m@br(x)=2"], "\(above)") }
    }

    /// Every text in these tests that the keys can type: the lines they
    /// type, and other words, which are as good. The tests of the sign itself
    /// type the lines that turn, and are left out.
    private static func typed() throws -> Set<String> {
        let files = try CommittedFile.names(in: "Tests/WorksheetTests")
            .filter { $0.hasSuffix(".swift") && !$0.hasPrefix("DefiningSign") }
        return try files.reduce(into: []) { found, file in
            let source = SavedExample.text(try CommittedFile.bytes("Tests/WorksheetTests/" + file))
            for text in source.matches(of: /"([^"\\\n]+)"/) where (try? Keyed.tree(String(text.output.1))) != nil {
                found.insert(String(text.output.1))
            }
        }
    }

    @Test func everyLineTheTestsTypeReadsAsBeforeOnceTypedByEditsButADefinition() throws {
        let lines = try Self.typed()
        #expect(lines.count > 170 && lines.isSuperset(of: ["f(x):x^2>+1", "g(f):f(2)^2", "a:3+"]))
        for (above, expected) in zip(Self.above, [["f(t)=3", "f(x)=5"], []]) {
            let worksheet = try Worksheet().pressing(above)
            let differ = try lines.filter { keys in
                let line = try #require(try worksheet.pressing([keys]).lines.last)
                let tree = try Keyed.tree(keys)
                let isRead = try Self.outcome(tree, line.names) == Self.outcome(line.expression, line.names)
                return !isRead || !line.expression.hasSameContent(as: tree)
            }
            #expect(differ.sorted() == expected, "\(above)")
        }
    }

    /// Each function the tests define by `:=` is the same line typed with `=`.
    @Test func aFunctionDefinedByEqualsIsTheLineTheOtherKeyTypes() throws {
        let functions = try Self.typed().filter { keys in
            let tree = try Keyed.tree(keys)
            return tree.functionHead != nil && tree.root.nodes[2].kind == .defines
        }
        #expect(functions.count > 40)
        for keys in functions {
            let line = try #require(try Worksheet().pressing([keys.replacing(":", with: "=")]).lines.first)
            #expect(line.expression.hasSameContent(as: try Keyed.tree(keys)), "\(keys)")
        }
    }
}
