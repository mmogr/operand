import TestSupport
import Testing

@testable import ExpressionCore

/// Properties of the cursor's moves over generated trees of every kind,
/// nested, with empty and absent slots.
struct CursorWalkTests {
    private static let seeds = UInt64(1)...200

    /// The number of places a tree has, counted without the cursor: one more
    /// than the row's length in every slot.
    private func placeCount(_ tree: ExpressionTree) -> Int {
        var count = tree.root.nodes.count + 1
        tree.root.walk(in: .root) { node, _, _ in count += node.kind.slots.map { $0.slot.nodes.count + 1 }.reduce(0, +)
        }
        return count
    }

    /// The places a run of one move visits from `start` until it stays put.
    private func run(_ tree: ExpressionTree, from start: Cursor, _ move: CursorMove) throws -> [Cursor] {
        let limit = tree.places.count
        var visited = [start]
        while let next = tree.moving(visited[visited.count - 1], move), next != visited[visited.count - 1] {
            visited.append(next)
            try #require(visited.count <= limit)
        }
        return visited
    }

    @Test func movingRightVisitsEveryPlaceOnceAndLeftVisitsThemBackwards() throws {
        for seed in Self.seeds {
            var generator = TreeGenerator(seed: seed)
            let tree = generator.tree()
            let places = tree.places
            #expect(places.count == placeCount(tree), "seed \(seed)")
            #expect(Set(places).count == places.count, "seed \(seed)")
            #expect(places.first == Cursor(slot: .root, offset: 0), "seed \(seed)")
            #expect(places.last == Cursor(slot: .root, offset: tree.root.nodes.count), "seed \(seed)")
            let first = try #require(places.first)
            let last = try #require(places.last)
            #expect(try run(tree, from: first, .right) == places, "seed \(seed)")
            #expect(try run(tree, from: last, .left) == places.reversed(), "seed \(seed)")
        }
    }

    @Test func everyMoveReachesAPlaceAndAMoveThatMovedIsUndoneByItsOpposite() throws {
        for seed in Self.seeds {
            var generator = TreeGenerator(seed: seed)
            let tree = generator.tree()
            let places = Set(tree.places)
            for place in tree.places {
                #expect(tree.contains(place), "seed \(seed) \(place)")
                let right = try #require(tree.moving(place, .right), "seed \(seed) \(place)")
                let left = try #require(tree.moving(place, .left), "seed \(seed) \(place)")
                let next = try #require(tree.moving(place, .nextSlot), "seed \(seed) \(place)")
                #expect(places.isSuperset(of: [right, left, next]), "seed \(seed) \(place)")
                if right != place { #expect(tree.moving(right, .left) == place, "seed \(seed) \(place)") }
                if left != place { #expect(tree.moving(left, .right) == place, "seed \(seed) \(place)") }
            }
        }
    }

    @Test func nextSlotGoesForwardInReadingOrder() {
        for seed in Self.seeds {
            var generator = TreeGenerator(seed: seed)
            let tree = generator.tree()
            let places = tree.places
            for (index, place) in places.enumerated() {
                guard let reached = tree.moving(place, .nextSlot), let target = places.firstIndex(of: reached) else {
                    Issue.record("seed \(seed) \(place)")
                    continue
                }
                #expect(place.slot == .root ? target == index : target > index, "seed \(seed) \(place)")
            }
        }
    }

    @Test func listingAndMovingThroughATreeAtTheBoundsFitASmallStack() throws {
        let trees = [try TreeBoundsTests.deepest(), try TreeBoundsTests.longest()]
        let outcome = SmallStack.run {
            trees.allSatisfy { tree in
                let places = tree.places
                guard let first = places.first, let last = places.last else { return false }
                // The first node made is the innermost in the deepest tree.
                guard let inner = tree.location(of: NodeID(1)) else { return false }
                let innermost = Cursor(slot: inner.slot, offset: inner.offset)
                let moved = [first, last, places[places.count / 2], innermost].allSatisfy { place in
                    CursorMove.allCases.allSatisfy { tree.moving(place, $0).map(tree.contains) == true }
                }
                return moved && tree.moving(first, .left) == first && tree.moving(last, .right) == last
            }
        }
        #expect(outcome)
    }
}
