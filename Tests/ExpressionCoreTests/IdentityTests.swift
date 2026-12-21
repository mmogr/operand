import Testing

@testable import ExpressionCore

/// A node's identity is its own, not where it sits: an edit elsewhere in
/// the tree leaves every other node with the identity and the place it had.
struct IdentityTests {
    /// Every node's identity and where it is, skipping those under `skipped`.
    private func places(_ tree: ExpressionTree, skipping skipped: SlotReference? = nil) -> [NodeID: NodeLocation] {
        var under: Set<NodeID> = []
        if let skipped, let slot = tree.slot(skipped) {
            slot.walk(in: skipped) { node, _, _ in under.insert(node.id) }
        }
        var found: [NodeID: NodeLocation] = [:]
        tree.root.walk(in: .root) { node, slot, offset in
            if !under.contains(node.id) { found[node.id] = NodeLocation(slot: slot, offset: offset) }
        }
        return found
    }

    /// Every slot of a tree, the line's own first.
    private func slots(_ tree: ExpressionTree) -> [SlotReference] {
        var found: [SlotReference] = [.root]
        tree.root.walk(in: .root) { node, _, _ in found += node.kind.slots.map { .slot($0.role, template: node.id) } }
        return found
    }

    @Test func emptyingOneSlotLeavesEveryOtherNodeWhereItWas() throws {
        for seed in UInt64(1)...200 {
            var generator = TreeGenerator(seed: seed)
            var random = SeededGenerator(seed: seed)
            let tree = generator.tree()
            let slot = try #require(slots(tree).randomElement(using: &random))
            let edited = try tree.replacing(slot, with: Slot())
            #expect(places(edited) == places(tree, skipping: slot), "seed \(seed)")
            #expect(edited.slot(slot) == Slot(), "seed \(seed)")
            #expect(edited.malformation == nil, "seed \(seed)")
        }
    }

    @Test func aNodeKeepsItsIdentityWhenASiblingIsTypedBeforeIt() throws {
        let tree = try TreeNotation.tree("@frac(x;2)")
        let fraction = tree.root.nodes[0]
        let xNode = try #require(fraction.kind.slots.first?.slot.nodes.first)
        let why = Node(id: NodeID(10), kind: .name(Name("y")!))
        let numerator = SlotReference.slot(.numerator, template: fraction.id)
        let edited = try tree.replacing(numerator, with: Slot([why, Node(id: NodeID(11), kind: .plus), xNode]))
        #expect(edited.location(of: xNode.id) == NodeLocation(slot: numerator, offset: 2))
        #expect(edited.location(of: fraction.id) == NodeLocation(slot: .root, offset: 0))
    }

    @Test func aNodeAndItsSlotsKeepTheirNamesWhenItIsWrapped() throws {
        let tree = try TreeNotation.tree("@frac(x;2)+1")
        let fraction = tree.root.nodes[0]
        let denominator = SlotReference.slot(.denominator, template: fraction.id)
        let brackets = Node(id: NodeID(10), kind: .brackets(Slot(tree.root.nodes)))
        let edited = try tree.replacing(.root, with: Slot([brackets]))
        let inside = NodeLocation(slot: .slot(.contents, template: brackets.id), offset: 0)
        #expect(edited.location(of: fraction.id) == inside)
        #expect(edited.node(at: inside) == fraction)
        #expect(edited.slot(denominator) == tree.slot(denominator))
    }

    @Test func aTreeReadBackTakesNewNodesWithoutRepeatingAnIdentity() throws {
        let fixture = try TreeFixture.cases()
        let written = try #require(fixture.first { $0.name == "templates nested in templates" })
        var read = [try ExpressionTree(encoded: written.bytes)]
        for seed in UInt64(1)...200 {
            var generator = TreeGenerator(seed: seed)
            read.append(try ExpressionTree(encoded: generator.tree().encoded))
        }
        for tree in read {
            let ids = IdentitySource(after: tree)
            let new = Slot([Node(id: try ids.make(), kind: .digit(Digit(3)!)), Node(id: try ids.make(), kind: .comma)])
            for slot in slots(tree) {
                let edited = try tree.replacing(slot, with: Slot(tree.slot(slot)!.nodes + new.nodes))
                #expect(edited.malformation == nil, "\(slot)")
            }
        }
    }

    @Test func anEditThatWouldRepeatAnIdentityIsRefused() throws {
        let tree = try TreeNotation.tree("@frac(x;2)")
        let fraction = tree.root.nodes[0]
        #expect(throws: TreeEditError.malformed(.repeatedIdentity(fraction.id))) {
            try tree.replacing(.slot(.denominator, template: fraction.id), with: Slot([fraction]))
        }
    }

    @Test func aSlotIsFoundByItsTemplateAndItsRole() throws {
        let tree = try TreeNotation.tree("@int(0;1;@frac(x+1;2);x)")
        let integral = tree.root.nodes[0].id
        #expect(tree.slot(.root) == tree.root)
        #expect(tree.slot(.slot(.lowerLimit, template: integral)) == tree.root.nodes[0].kind.slots[0].slot)
        #expect(tree.slot(.slot(.variable, template: integral))?.nodes.map(\.kind) == [.name(Name("x")!)])
        #expect(tree.slot(.slot(.body, template: integral)) == nil)
        #expect(tree.slot(.slot(.numerator, template: NodeID(99))) == nil)
    }

    @Test func aSlotThatIsNotThereCannotBeReplaced() throws {
        let tree = try TreeNotation.tree("@sqrt(x)+1")
        let root = tree.root.nodes[0].id
        let one = tree.root.nodes[2].id
        for reference in [
            SlotReference.slot(.index, template: root), .slot(.numerator, template: root),
            .slot(.contents, template: one), .slot(.radicand, template: NodeID(99)),
        ] {
            #expect(throws: TreeEditError.noSuchSlot(reference)) { try tree.replacing(reference, with: Slot()) }
        }
        #expect(tree.location(of: NodeID(99)) == nil)
        #expect(tree.node(at: NodeLocation(slot: .root, offset: 3)) == nil)
    }
}
