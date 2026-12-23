import TestSupport
import Testing

@testable import ExpressionCore

/// Reading over generated trees and over rows at the node bound.
struct ReadingPropertyTests {
    /// Every slot of a tree and its row.
    static func rows(of tree: ExpressionTree) -> [(SlotReference, [Node])] {
        var found: [(SlotReference, [Node])] = [(.root, tree.root.nodes)]
        tree.root.walk(in: .root) { node, _, _ in
            found += node.kind.slots.map { (.slot($0.role, template: node.id), $0.slot.nodes) }
        }
        return found
    }

    /// Where the operand ending at `end` starts by the reading's tokens: the
    /// number token holding the node before `end`, or the primary before a
    /// run of factorial and degree marks ending there; `end` when there is
    /// none.
    static func operandStart(in tokens: [RowToken], before end: Int) -> Int {
        guard var index = tokens.lastIndex(where: { $0.range.lowerBound < end }) else { return end }
        if case .number = tokens[index].kind { return tokens[index].range.lowerBound }
        while index >= 0, tokens[index].isFactorial || tokens[index].isDegree { index -= 1 }
        guard index >= 0, tokens[index].isPrimary else { return end }
        return tokens[index].range.lowerBound
    }

    @Test func numbersAndFactorialsEndWhereTheOperandRuleSays() throws {
        var compared = 0
        for seed in UInt64(1)...200 {
            var generator = TreeGenerator(seed: seed)
            let tree = generator.tree()
            for (slot, row) in Self.rows(of: tree) {
                guard let tokens = try? RowToken.tokens(of: row, in: slot) else { continue }
                for end in 1...max(row.count, 1) where end <= row.count {
                    let before = row[end - 1].kind
                    guard before.isPartOfANumber || before == .factorial || before == .degree else { continue }
                    let operand = try #require(tree.operand(before: Cursor(slot: slot, offset: end)))
                    if before.isPartOfANumber, end < row.count, row[end].kind.isPartOfANumber { continue }
                    #expect(operand.range.lowerBound == Self.operandStart(in: tokens, before: end), "seed \(seed)")
                    compared += 1
                }
            }
        }
        #expect(compared > 500)
    }

    @Test func aGeneratedTreeReadsOrIsRefusedAndWhatItReadsIsWritten() throws {
        var read = 0
        var refused = 0
        for seed in UInt64(1)...300 {
            var generator = TreeGenerator(seed: seed)
            let tree = generator.tree()
            do {
                let structure = try tree.read()
                #expect(try Structure(encoded: structure.encoded()) == structure, "seed \(seed)")
                read += 1
            } catch let refusal as ReadingRefusal {
                #expect(tree.contains(refusal.place), "seed \(seed)")
                refused += 1
            }
        }
        #expect(read + refused == 300)
    }

    @Test func aRowAtTheNodeBoundIsReadOnASmallStack() throws {
        let bound = ExpressionTree.maximumNodes
        // An odd count, so a row of alternating numbers and operators ends in
        // a number.
        func row(_ kinds: (Int) -> NodeKind) throws -> ExpressionTree {
            try ExpressionTree(root: Slot((1...bound - 1).map { Node(id: NodeID($0), kind: kinds($0)) }))
        }
        let letter = NodeKind.name(Name("x")!)
        let sum = try row { $0 % 2 == 1 ? .digit(Digit(1)!) : .plus }
        let difference = try row { $0 % 2 == 1 ? .digit(Digit(1)!) : .minus }
        let product = try row { _ in letter }
        let factorials = try row { $0 == 1 ? letter : .factorial }
        let quotient = try row { $0 % 2 == 1 ? .digit(Digit(1)!) : .divide }
        #expect(
            SmallStack.run {
                (try? sum.read()) != nil && (try? difference.read()) != nil && (try? product.read()) != nil
            })
        #expect(
            SmallStack.run {
                do {
                    _ = try factorials.read()
                    return false
                } catch let refusal as ReadingRefusal {
                    return refusal.reason == .doubleFactorial
                } catch {
                    return false
                }
            })
        #expect(
            SmallStack.run {
                do {
                    _ = try quotient.read()
                    return false
                } catch let refusal as ReadingRefusal {
                    return refusal.reason == .tooDeep
                } catch {
                    return false
                }
            })
    }

    @Test func aTreeAtTheDepthBoundIsReadOnASmallStack() throws {
        let depth = ExpressionTree.maximumDepth
        let ids = IdentitySource()
        func nested(_ wrap: (Slot, Slot) -> NodeKind) throws -> ExpressionTree {
            var slot = Slot([Node(id: try ids.make(), kind: .name(Name("x")!))])
            for _ in 0..<depth {
                let one = Slot([Node(id: try ids.make(), kind: .digit(Digit(1)!))])
                slot = Slot([Node(id: try ids.make(), kind: wrap(slot, one))])
            }
            return try ExpressionTree(root: slot)
        }
        let trees = [
            try nested { inner, _ in .brackets(inner) }, try nested { .fraction(numerator: $0, denominator: $1) },
            try nested { .power(base: $0, exponent: $1) }, try TreeBoundsTests.deepest(),
        ]
        for tree in trees {
            #expect(SmallStack.run { (try? tree.read()) != nil || tree == trees[3] })
        }
        for (shape, tree) in try CallReadingTests.nested() {
            #expect(
                SmallStack.run {
                    guard let read = try? tree.read(with: CallReadingTests.names),
                        let written = try? ExpressionTree(writing: read, ids: IdentitySource())
                    else { return false }
                    return (try? written.read(with: CallReadingTests.names)) == read
                        && tree.path(from: Cursor(slot: .root, offset: 0), with: CallReadingTests.names).count > 1
                }, "\(shape)")
        }
    }
}
