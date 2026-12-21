import Testing

@testable import ExpressionCore

/// Sequences of edits from a seeded generator, over generated trees. These
/// hold that every edit's result is well formed and within the bounds, that
/// the cursor names a place, and that nodes an edit does not touch keep
/// their identities; they say nothing about whether a row reads as maths.
struct EditPropertyTests {
    static let seeds = UInt64(1)...50
    static let edits = 200

    /// What each node is, without its slots, by identity.
    static func contents(_ tree: ExpressionTree) -> [NodeID: String] {
        var found: [NodeID: String] = [:]
        tree.root.walk(in: .root) { node, _, _ in
            let parts = node.kind.parts
            found[node.id] = "\(parts.tag) \(parts.payload)"
        }
        return found
    }

    /// The identities in and under a run.
    static func identities(in selection: Selection, of tree: ExpressionTree) -> Set<NodeID> {
        let run = Slot(Array(tree.slot(selection.slot)!.nodes[selection.range]))
        var found: Set<NodeID> = []
        run.walk(in: selection.slot) { node, _, _ in found.insert(node.id) }
        return found
    }

    @Test func everyEditGivesAWellFormedTreeAPlaceAndLeavesOtherNodesAsTheyWere() throws {
        var applied = 0
        var refused = 0
        for seed in Self.seeds {
            var trees = TreeGenerator(seed: seed)
            var steps = EditGenerator(seed: seed)
            var tree = trees.tree(depth: 2)
            let ids = IdentitySource(after: tree)
            var cursor = steps.place(in: tree)
            for _ in 0..<Self.edits {
                let before = Self.contents(tree)
                var removed: Set<NodeID> = []
                let edited: Edited
                do {
                    switch steps.step(in: tree) {
                    case .atCursor(let edit): edited = try tree.applying(edit, at: cursor, ids: ids)
                    case .overSelection(let edit, let selection):
                        if case .insert = edit { removed = Self.identities(in: selection, of: tree) }
                        edited = try tree.applying(edit, over: selection, ids: ids)
                    case .move(let move):
                        cursor = try #require(tree.moving(cursor, move))
                        continue
                    }
                } catch TreeEditError.malformed(.tooDeep), TreeEditError.malformed(.tooManyNodes) {
                    refused += 1
                    continue
                }
                applied += 1
                #expect(edited.tree.malformation == nil, "seed \(seed)")
                #expect(edited.tree.contains(edited.cursor), "seed \(seed)")
                let after = Self.contents(edited.tree)
                for (id, content) in before where !removed.contains(id) {
                    #expect(after[id] == content, "seed \(seed) \(id)")
                }
                #expect(after.count == before.count - removed.count + 1, "seed \(seed)")
                (tree, cursor) = (edited.tree, edited.cursor)
            }
        }
        #expect(applied > 5_000)
        #expect(refused < applied / 10)
    }
}
