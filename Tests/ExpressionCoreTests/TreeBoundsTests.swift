import Foundation
import Testing

@testable import ExpressionCore

/// A tree is at most `maximumDepth` templates deep and `maximumNodes` nodes
/// long. Building, editing and reading each refuse one beyond, and every walk
/// of a tree at the bounds fits the 512 KB stack of a phone's secondary
/// thread.
struct TreeBoundsTests {
    /// Brackets in brackets, `depth` deep, holding `x`, with identities
    /// from 1 in reading order.
    static func nested(_ depth: Int) -> Slot {
        var slot = Slot([Node(id: NodeID(depth + 1), kind: .name(Name("x")!))])
        for level in stride(from: depth, through: 1, by: -1) {
            slot = Slot([Node(id: NodeID(level), kind: .brackets(slot))])
        }
        return slot
    }

    /// A tree `ExpressionTree.maximumDepth` deep through every kind of
    /// template in turn, with a digit beside each.
    static func deepest() throws -> ExpressionTree {
        let ids = IdentitySource()
        var generator = TreeGenerator(seed: 1)
        let templates = KindTag.allCases.filter { !generator.kind($0, depth: 1).slots.isEmpty }
        var slot = Slot([Node(id: try ids.make(), kind: .name(Name("x")!))])
        for level in 0..<ExpressionTree.maximumDepth {
            var parts = generator.kind(templates[level % templates.count], depth: 0).parts
            parts.slots = parts.slots.map { ($0.role, Slot()) }
            parts.slots[parts.slots.count - 1].slot = slot
            slot = Slot([
                Node(id: try ids.make(), kind: try NodeKind(parts)),
                Node(id: try ids.make(), kind: .digit(Digit(level % 10)!)),
            ])
        }
        return try ExpressionTree(root: slot)
    }

    /// The most nodes a tree holds: a number with that many digits.
    static func longest() throws -> ExpressionTree {
        try ExpressionTree(
            root: Slot((1...ExpressionTree.maximumNodes).map { Node(id: NodeID($0), kind: .digit(Digit($0 % 10)!)) }))
    }

    @Test func aTreeAtEachBoundIsWellFormedAndOneBeyondIsNot() throws {
        #expect(try ExpressionTree(root: Self.nested(ExpressionTree.maximumDepth)).malformation == nil)
        #expect(throws: Malformation.tooDeep) { try ExpressionTree(root: Self.nested(ExpressionTree.maximumDepth + 1)) }
        #expect(throws: Malformation.tooDeep) { try ExpressionTree(root: Self.nested(1_000)) }
        #expect(try Self.longest().root.nodes.count == ExpressionTree.maximumNodes)
        let beyond = Slot((1...ExpressionTree.maximumNodes + 1).map { Node(id: NodeID($0), kind: .plus) })
        #expect(throws: Malformation.tooManyNodes) { try ExpressionTree(root: beyond) }
    }

    @Test func readingRefusesATreeBeyondEachBound() throws {
        let deep = ExpressionTree(unchecked: Self.nested(ExpressionTree.maximumDepth + 1))
        #expect(throws: TreeDecodingError.malformed(.tooDeep)) { try ExpressionTree(encoded: deep.encoded) }
        let deeper = ExpressionTree(unchecked: Self.nested(200))
        #expect(throws: TreeDecodingError.malformed(.tooDeep)) { try ExpressionTree(encoded: deeper.encoded) }
        let long = ExpressionTree(
            unchecked: Slot((1...ExpressionTree.maximumNodes + 1).map { Node(id: NodeID($0), kind: .plus) }))
        #expect(throws: TreeDecodingError.malformed(.tooManyNodes)) { try ExpressionTree(encoded: long.encoded) }
        let longName = #"{"version":1,"root":[{"id":1,"kind":"name","name":"\#(String(repeating: "a", count: 33))"}]}"#
        #expect(throws: TreeDecodingError.invalidName(String(repeating: "a", count: 33))) {
            try ExpressionTree(encoded: Array(longName.utf8))
        }
    }

    // The kind with the most bytes written: every slot present and empty,
    // a name of the longest, and the longest constant. One case per kind,
    // with no `default`, so a new kind is measured before this compiles;
    // the lint counts each case as a branch.
    // swiftlint:disable:next cyclomatic_complexity
    static func largest(_ tag: KindTag) throws -> NodeKind {
        let roles: [SlotRole]
        switch tag {
        case .digit, .decimalPoint, .name, .constant, .plus, .minus, .times, .divide, .equals, .defines, .factorial,
            .degree, .comma:
            roles = []
        case .fraction: roles = [.numerator, .denominator]
        case .power: roles = [.base, .exponent]
        case .root: roles = [.index, .radicand]
        case .function: roles = [.argument]
        case .absoluteValue, .brackets: roles = [.contents]
        case .integral: roles = [.lowerLimit, .upperLimit, .integrand, .variable]
        case .sum, .product: roles = [.variable, .lowerLimit, .upperLimit, .body]
        case .limit: roles = [.variable, .target, .body]
        case .derivative: roles = [.variable, .body]
        case .matrix:
            let largest = MatrixSize(rows: MatrixCells.maximumRows, columns: MatrixCells.maximumColumns)!
            roles = MatrixCells(empty: largest).slots.map(\.role)
        }
        let payload: NodeParts.Payload =
            switch tag {
            case .digit: .digit(Digit(9)!)
            case .name, .function: .name(Name(String(repeating: "ω", count: Name.maximumLength))!)
            case .constant: .constant(.infinity)
            default: .nothing
            }
        return try NodeKind(NodeParts(tag: tag, payload: payload, slots: roles.map { ($0, Slot()) }))
    }

    @Test func theLongestTreeFitsTheByteBoundAndOneByteMoreIsRefusedUnread() throws {
        let envelope = ExpressionTree(unchecked: Slot()).encoded.count
        var longest = 0
        var widest = KindTag.digit
        // A matrix counts a node for each cell as well as its own.
        func weight(_ tag: KindTag) throws -> Int { tag == .matrix ? 1 + (try Self.largest(tag)).slots.count : 1 }
        for tag in KindTag.allCases {
            let one = ExpressionTree(unchecked: Slot([Node(id: NodeID(NodeID.maximum), kind: try Self.largest(tag))]))
            let size = (one.encoded.count - envelope + 1) / (try weight(tag))
            #expect(size <= 199, "\(tag)")
            if size > longest { (longest, widest) = (size, tag) }
        }
        let count = ExpressionTree.maximumNodes / (try weight(widest))
        let ids = (NodeID.maximum - count + 1)...NodeID.maximum
        let tree = try ExpressionTree(root: Slot(try ids.map { Node(id: NodeID($0), kind: try Self.largest(widest)) }))
        #expect(tree.encoded.count <= ExpressionTree.maximumEncodedBytes)
        #expect(try ExpressionTree(encoded: tree.encoded) == tree)
        let over = [UInt8](repeating: UInt8(ascii: "1"), count: ExpressionTree.maximumEncodedBytes + 1)
        #expect(throws: TreeDecodingError.tooManyBytes(ExpressionTree.maximumEncodedBytes + 1)) {
            try ExpressionTree(encoded: over)
        }
        let atTheBound = [UInt8](repeating: UInt8(ascii: "1"), count: ExpressionTree.maximumEncodedBytes)
        #expect(throws: TreeDecodingError.unreadable) { try ExpressionTree(encoded: atTheBound) }
    }

    @Test func anEditBeyondEachBoundIsRefused() throws {
        let tree = try ExpressionTree(root: Self.nested(ExpressionTree.maximumDepth))
        let inner = SlotReference.slot(.contents, template: NodeID(ExpressionTree.maximumDepth))
        let wrapped = Slot([Node(id: NodeID(9_000), kind: .brackets(Slot()))])
        #expect(throws: TreeEditError.malformed(.tooDeep)) { try tree.replacing(inner, with: wrapped) }
        let long = try Self.longest()
        #expect(throws: TreeEditError.malformed(.tooManyNodes)) {
            try long.replacing(.root, with: Slot(long.root.nodes + [Node(id: NodeID(20_000), kind: .plus)]))
        }
    }

    @Test func readingWritingAndWalkingATreeAtTheBoundsFitASmallStack() throws {
        let trees = [try Self.deepest(), try Self.longest()]
        let outcome = SmallStack.run {
            trees.allSatisfy { tree in
                guard let read = try? ExpressionTree(encoded: tree.encoded), read == tree else { return false }
                var count = 0
                tree.root.walk(in: .root) { _, _, _ in count += 1 }
                return tree.malformation == nil && read.hasSameContent(as: tree) && count > 0
                    && tree.location(of: NodeID(count)) != nil
                    && (try? IdentitySource(after: read).make()) != nil
            }
        }
        #expect(outcome)
        #expect(try Self.deepest().malformation == nil)
        let deeper = ExpressionTree(unchecked: Self.nested(250)).encoded
        #expect(SmallStack.run { (try? ExpressionTree(encoded: deeper)) == nil })
    }
}

/// Runs work on a thread of its own with a 512 KB stack, the size of a
/// phone's secondary thread, and waits for it. A stack that overflows ends
/// the test run.
enum SmallStack {
    final class Box: @unchecked Sendable {
        var value = false
    }

    static func run(_ work: @escaping @Sendable () -> Bool) -> Bool {
        let box = Box()
        let done = DispatchSemaphore(value: 0)
        let thread = Thread {
            box.value = work()
            done.signal()
        }
        thread.stackSize = 512 * 1_024
        thread.start()
        done.wait()
        return box.value
    }
}
