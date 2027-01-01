import Foundation
import Testing

@testable import ExpressionCore

/// The reading fixture, `fixtures/reading.tsv`: one case a line, its name, the
/// rule or refusal it is a case of (or `trial`, for what a person types for
/// a request of the engine trial, or `probe`, for a row typed key by key with
/// its meaning written down before it was read), the row in
/// `TreeNotation`, and what it must read to: a structure in its encoded
/// form, or `refused`, the refusal's name and the row with its place marked
/// `{` and `}`.
struct ReadingTests {
    struct Case {
        let name: String
        let tag: String
        let row: String
        let expected: String
    }

    static func cases() throws -> [Case] {
        let text = String(bytes: try TreeFixture.bytes(of: "reading.tsv"), encoding: .utf8) ?? ""
        return text.split(separator: "\n").map { line in
            let parts = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            return Case(name: parts[0], tag: parts[1], row: parts[2], expected: parts.count > 3 ? parts[3] : "")
        }
    }

    /// What a tree reads to, written as the fixture writes it.
    static func outcome(of tree: ExpressionTree) throws -> String {
        do {
            let encoded = try tree.read().encoded()
            let prefix = #"{"version":1,"expression":"#.utf8.count
            return String(bytes: encoded.dropFirst(prefix).dropLast(), encoding: .utf8) ?? ""
        } catch let refusal as ReadingRefusal {
            return "refused \(refusal.reason.rawValue) " + TreeNotation.text(tree, selection: refusal.place)
        }
    }

    @Test func everyCaseReadsAsTheFixtureSays() throws {
        let cases = try Self.cases()
        for row in cases {
            #expect(try Self.outcome(of: TreeNotation.tree(row.row)) == row.expected, "\(row.name)")
        }
        #expect(cases.count == 459)
    }

    @Test func everyRuleAndEveryRefusalHasACase() throws {
        let tags = Set(try Self.cases().map(\.tag))
        let named =
            ReadingRule.allCases.map(\.rawValue) + ReadingRefusal.Reason.allCases.map(\.rawValue) + ["trial", "probe"]
        #expect(Set(named) == tags)
        for refusal in ReadingRefusal.Reason.allCases {
            let refused = try Self.cases().filter { $0.tag == refusal.rawValue }
            #expect(refused.allSatisfy { $0.expected.hasPrefix("refused \(refusal.rawValue) ") }, "\(refusal)")
        }
        for rule in ReadingRule.allCases {
            #expect(
                try Self.cases().filter { $0.tag == rule.rawValue }.allSatisfy { !$0.expected.hasPrefix("refused") })
        }
    }

    @Test func everyTreeOfTheTrialIsACaseOfTheFixture() throws {
        let typed = TrialExpressionTests.requests.flatMap { $0.arguments + $0.answers }
        #expect(try Self.cases().filter { $0.tag == "trial" }.map(\.row) == typed)
    }

    @Test func aFunctionNamedAsAHeadIsRefused() throws {
        // A head with a hyphen in it, as a limit's from one side, is no
        // name, so no function can be spelt as it.
        let spelt = Head.reserved.sorted().compactMap(Name.init)
        #expect(Head.reserved.subtracting(spelt.map(\.text)) == ["limit-left", "limit-right", "matrix-of"])
        for name in spelt {
            let word = name.text
            let function = Node(
                id: NodeID(1),
                kind: .function(name, argument: Slot([Node(id: NodeID(2), kind: .name(Name("x")!))])))
            let tree = try ExpressionTree(root: Slot([function]))
            let refusal = #expect(throws: ReadingRefusal.self, "\(word)") { try tree.read() }
            #expect(refusal?.reason == .functionNameIsAHead, "\(word)")
            #expect(refusal?.place == Selection(slot: .root, range: 0..<1), "\(word)")
        }
    }
}
