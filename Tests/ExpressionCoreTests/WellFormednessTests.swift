import Testing

@testable import ExpressionCore

/// A tree is well formed when its identities are in range and on one node
/// each, and it is within its bounds (`TreeBoundsTests`). The types rule out
/// a digit outside 0 to 9 and a name outside its alphabet, and these tests
/// show that they do.
struct WellFormednessTests {
    private let letter = NodeKind.name(Name("x")!)

    @Test func treesWhoseNodesComeFromOneSourceAreWellFormed() throws {
        for seed in UInt64(1)...200 {
            var generator = TreeGenerator(seed: seed)
            #expect(generator.tree().malformation == nil, "seed \(seed)")
        }
        #expect(try TreeNotation.tree("@int(0;1;@frac(x+1;2);x)").malformation == nil)
    }

    @Test func rowsThatDoNotReadAsMathsAreWellFormed() throws {
        for notation in ["1+", "1..2", "@int(x;x+1)", "=:=,!", "@frac(;)", "@br()", "+", "π∞"] {
            #expect(try TreeNotation.tree(notation).malformation == nil, "\(notation)")
        }
    }

    @Test func anIdentityRepeatedInOneRowIsFound() {
        let tree = ExpressionTree(
            unchecked: Slot([Node(id: NodeID(1), kind: letter), Node(id: NodeID(1), kind: .plus)]))
        #expect(tree.malformation == .repeatedIdentity(NodeID(1)))
    }

    @Test func anIdentityRepeatedInATemplatesOwnSlotIsFound() {
        let inner = Node(id: NodeID(2), kind: letter)
        let tree = ExpressionTree(unchecked: Slot([Node(id: NodeID(2), kind: .brackets(Slot([inner])))]))
        #expect(tree.malformation == .repeatedIdentity(NodeID(2)))
    }

    @Test func anIdentityRepeatedInTwoSlotsOfOneTemplateIsFound() {
        let fraction = NodeKind.fraction(
            numerator: Slot([Node(id: NodeID(3), kind: letter)]), denominator: Slot([Node(id: NodeID(3), kind: letter)])
        )
        let tree = ExpressionTree(unchecked: Slot([Node(id: NodeID(1), kind: fraction)]))
        #expect(tree.malformation == .repeatedIdentity(NodeID(3)))
    }

    @Test func anIdentityRepeatedFarApartIsFound() {
        let deep = NodeKind.power(base: Slot([Node(id: NodeID(9), kind: letter)]), exponent: Slot())
        let tree = ExpressionTree(
            unchecked: Slot([
                Node(id: NodeID(9), kind: .digit(Digit(4)!)), Node(id: NodeID(1), kind: .plus),
                Node(id: NodeID(2), kind: .absoluteValue(Slot([Node(id: NodeID(3), kind: deep)]))),
            ]))
        #expect(tree.malformation == .repeatedIdentity(NodeID(9)))
    }

    @Test func theFirstRepeatInReadingOrderIsTheOneNamed() {
        let tree = ExpressionTree(
            unchecked: Slot([
                Node(id: NodeID(5), kind: letter), Node(id: NodeID(6), kind: letter), Node(id: NodeID(6), kind: letter),
                Node(id: NodeID(5), kind: letter),
            ]))
        #expect(tree.malformation == .repeatedIdentity(NodeID(6)))
    }

    @Test func aDigitIsZeroToNine() {
        #expect((0...9).allSatisfy { Digit($0)?.value == $0 })
        #expect(Digit(10) == nil)
        #expect(Digit(-1) == nil)
    }

    @Test func anIdentityOutsideItsRangeIsFound() {
        for value in [0, -1, NodeID.maximum + 1, Int.max] {
            let tree = ExpressionTree(unchecked: Slot([Node(id: NodeID(value), kind: letter)]))
            #expect(tree.malformation == .identityOutOfRange(NodeID(value)), "\(value)")
        }
        let highest = ExpressionTree(unchecked: Slot([Node(id: NodeID(NodeID.maximum), kind: letter)]))
        #expect(highest.malformation == nil)
    }

    @Test func aTreeThatIsNotWellFormedCannotBeBuilt() {
        let twice = Slot([Node(id: NodeID(1), kind: letter), Node(id: NodeID(1), kind: .plus)])
        #expect(throws: Malformation.repeatedIdentity(NodeID(1))) { try ExpressionTree(root: twice) }
        #expect(throws: Malformation.identityOutOfRange(NodeID(0))) {
            try ExpressionTree(root: Slot([Node(id: NodeID(0), kind: .plus)]))
        }
    }

    @Test func aWalkVisitsATemplateBeforeWhatItsSlotsHold() throws {
        let tree = try TreeNotation.tree("@frac(@br(x);y)+z")
        var visited: [Int] = []
        tree.root.walk(in: .root) { node, _, _ in visited.append(node.id.value) }
        #expect(visited == [1, 2, 3, 4, 5, 6])
        let nested = ExpressionTree(
            unchecked: Slot([
                Node(id: NodeID(1), kind: .brackets(Slot([Node(id: NodeID(2), kind: letter)]))),
                Node(id: NodeID(2), kind: letter),
            ]))
        #expect(nested.location(of: NodeID(2)) == NodeLocation(slot: .slot(.contents, template: NodeID(1)), offset: 0))
    }

    @Test func aNameIsLettersOfItsAlphabet() {
        let names = ["x", "e", "θ", "sin", "Area", "Ω", "ω", String(repeating: "a", count: Name.maximumLength)]
        #expect(names.allSatisfy { Name($0)?.text == $0 })
        let refused = [
            "", "x y", "2", "x2", "+", "x_1", " x", "∞", "π", "πr", "\u{1D70B}", "ℯ", "ⅈ", "\u{0430}", "ｘ", "\u{E9}",
            "e\u{301}", "ϖ", "ß", "Π", "Σ", "xΣ", String(repeating: "a", count: Name.maximumLength + 1),
        ]
        #expect(refused.allSatisfy { Name($0) == nil })
    }

    @Test func anIdentitySourceNeverRepeatsItselfAndRefusesWhenItHasNoneLeft() throws {
        let ids = IdentitySource()
        let made = try (0..<1000).map { _ in try ids.make() }
        #expect(Set(made).count == made.count)
        #expect(made.first == NodeID(1))
        let shared = ids
        #expect(try shared.make() == NodeID(1001))
        #expect(try ids.make() == NodeID(1002))
        let last = IdentitySource(first: NodeID.maximum)
        #expect(try last.make() == NodeID(NodeID.maximum))
        #expect(throws: IdentitiesExhausted()) { try last.make() }
        #expect(throws: IdentitiesExhausted()) { try IdentitySource(first: 0).make() }
        #expect(ids.next == 1_003)
        let reopened = IdentitySource(first: ids.next)
        #expect(try reopened.make() == NodeID(1_003))
        #expect(last.next == NodeID.maximum + 1)
    }

    @Test func aSourceAfterATreeStartsAboveItsHighestIdentity() throws {
        let tree = try TreeNotation.tree("x+@frac(1;2)")
        #expect(try IdentitySource(after: tree).make() == NodeID(6))
        #expect(try IdentitySource(after: ExpressionTree(root: Slot())).make() == NodeID(1))
        let full = try ExpressionTree(root: Slot([Node(id: NodeID(NodeID.maximum), kind: letter)]))
        #expect(throws: IdentitiesExhausted()) { try IdentitySource(after: full).make() }
        let wild = ExpressionTree(unchecked: Slot([Node(id: NodeID(Int.max), kind: letter)]))
        #expect(throws: IdentitiesExhausted()) { try IdentitySource(after: wild).make() }
    }
}
