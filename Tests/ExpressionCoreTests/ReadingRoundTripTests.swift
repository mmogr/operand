import Testing

@testable import ExpressionCore

/// Writing a structure as a tree and reading it back gives the same
/// structure, for generated structures of every head, and for every
/// writable case of `fixtures/structures.tsv`. The count is printed, since
/// ADR 0008's kill criterion names it.
struct ReadingRoundTripTests {
    @Test func everyGeneratedStructureReadsBackAsItWasWritten() throws {
        var written = 0
        var refused = 0
        var differ = 0
        for seed in UInt64(1)...4_000 {
            var generator = StructureGenerator(seed: seed)
            let structure = generator.line()
            let tree: ExpressionTree
            do {
                tree = try ExpressionTree(writing: structure, ids: IdentitySource())
            } catch {
                refused += 1
                continue
            }
            written += 1
            let read = try? tree.read()
            if read != structure { differ += 1 }
            #expect(read == structure, "seed \(seed): \(TreeNotation.text(tree))")
        }
        print("ReadingRoundTripTests: \(written) written, \(differ) read back otherwise, \(refused) refused at writing")
        #expect(differ == 0)
        #expect(written > 3_900)
    }

    @Test func everyAnswerOfTheTrialTheTreeCanHoldReadsBack() throws {
        let answers = try StructureCodingTests.cases().filter {
            $0.name.contains(": answer") || $0.name.contains(": root")
        }
        var held = 0
        for (name, bytes) in answers {
            let structure = try Structure(encoded: bytes)
            guard case .matrix = structure else {
                let tree = try ExpressionTree(writing: structure, ids: IdentitySource())
                #expect(try tree.read() == structure, "\(name)")
                held += 1
                continue
            }
            #expect(throws: WritingRefusal.matrixNotYetHeld) {
                try ExpressionTree(writing: structure, ids: IdentitySource())
            }
        }
        #expect(held == 32)
    }

    @Test func everyWritableStructureOfTheFixtureReadsBack() throws {
        for (name, bytes) in try StructureCodingTests.cases() {
            let structure = try Structure(encoded: bytes)
            do {
                let tree = try ExpressionTree(writing: structure, ids: IdentitySource())
                #expect(try tree.read() == structure, "\(name)")
            } catch let refusal as WritingRefusal {
                #expect([.matrixNotYetHeld, .listNotHeld].contains(refusal), "\(name)")
                if case .operation(.list, _) = structure {
                } else if case .matrix = structure {
                } else {
                    Issue.record("\(name) refused: \(refusal)")
                }
            }
        }
    }
}
