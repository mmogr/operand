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

    /// The identities backspace at `cursor` takes away: the atom or empty
    /// template before it, or a template unwrapped from its first slot, but
    /// not a matrix or a system that holds anything.
    static func removedByBackspace(at cursor: Cursor, of tree: ExpressionTree) -> Set<NodeID> {
        if cursor.offset > 0 {
            let before = tree.slot(cursor.slot)!.nodes[cursor.offset - 1]
            guard before.kind.slots.allSatisfy(\.slot.nodes.isEmpty) else { return [] }
            return [before.id]
        }
        guard case .slot(let role, let id) = cursor.slot, let place = tree.location(of: id),
            let kind = tree.node(at: place)?.kind
        else { return [] }
        // A blank row goes, and with two left the system, which is no node of a row.
        if case .row = role, tree.slot(cursor.slot)!.nodes.isEmpty {
            return kind.slots.count == SystemRows.minimum ? [id] : []
        }
        guard kind.slots.first?.role == role else { return [] }
        // A matrix or a system holding anything is stepped out of, and kept.
        switch kind {
        case .matrix, .system: if !kind.slots.allSatisfy(\.slot.nodes.isEmpty) { return [] }
        default: break
        }
        return [id]
    }

    /// The identities an edit takes away, and how many it makes.
    static func change(of step: EditGenerator.Step, at cursor: Cursor, in tree: ExpressionTree) -> (Set<NodeID>, Int) {
        switch step {
        case .atCursor(.backspace): return (removedByBackspace(at: cursor, of: tree), 0)
        case .overSelection(.backspace, let selection) where selection.range.isEmpty:
            return (
                removedByBackspace(at: Cursor(slot: selection.slot, offset: selection.range.lowerBound), of: tree), 0
            )
        case .overSelection(.backspace, let selection):
            // A term goes with its joining operator.
            let row = tree.slot(selection.slot)?.nodes ?? []
            let removed = RowLevels(nodes: row, role: nil).deleted(selection.range)
            return (identities(in: Selection(slot: selection.slot, range: removed), of: tree), 0)
        // The power, and the e that is its base or the sign it raises.
        case .atCursor(.insertPowerOfE), .overSelection(.insertPowerOfE, _), .atCursor(.nameSide),
            .overSelection(.nameSide, _):
            return ([], 2)
        // The name, the brackets and, where there is no run for them, what they hold.
        case .atCursor(.insertCall): return ([], 3)
        case .overSelection(.insertCall, let selection): return ([], selection.range.isEmpty ? 3 : 2)
        case .overSelection(.insert, let selection): return (identities(in: selection, of: tree), 1)
        case .atCursor, .overSelection, .move: return ([], 1)
        }
    }

    @Test func everyEditGivesAWellFormedTreeAPlaceAndLeavesOtherNodesAsTheyWere() throws {
        var applied = 0
        for seed in Self.seeds {
            var trees = TreeGenerator(seed: seed)
            var steps = EditGenerator(seed: seed)
            var tree = trees.tree(depth: 2)
            let ids = IdentitySource(after: tree)
            var cursor = steps.place(in: tree)
            for _ in 0..<Self.edits {
                let step = steps.step(in: tree)
                let edited: Edited
                switch step {
                case .atCursor(let edit): edited = try tree.applying(edit, at: cursor, ids: ids)
                case .overSelection(let edit, let selection):
                    edited = try tree.applying(edit, over: selection, ids: ids)
                case .move(let move):
                    cursor = try #require(tree.moving(cursor, move))
                    continue
                }
                applied += 1
                #expect(edited.tree.malformation == nil, "seed \(seed)")
                #expect(edited.tree.contains(edited.cursor), "seed \(seed)")
                let (before, after) = (Self.contents(tree), Self.contents(edited.tree))
                let (removed, made) = Self.change(of: step, at: cursor, in: tree)
                for (id, content) in before where !removed.contains(id) {
                    #expect(after[id] == content, "seed \(seed) \(id)")
                }
                #expect(removed.allSatisfy { after[$0] == nil }, "seed \(seed)")
                #expect(after.count == before.count - removed.count + made, "seed \(seed)")
                (tree, cursor) = (edited.tree, edited.cursor)
            }
        }
        #expect(applied > 5_000)
    }
}
