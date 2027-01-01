import Testing

@testable import ExpressionCore

/// Writing a structure as a tree and reading it back gives the same
/// structure after one rule and no other, that a fraction's sign is before it
/// (`Structure.withSignsBeforeFractions`), for generated structures of every
/// head, and for every writable case of `fixtures/structures.tsv`. The counts
/// are printed, since ADR 0008's kill criterion names them.
struct ReadingRoundTripTests {
    @Test func everyGeneratedStructureReadsBackAsItWasWritten() throws {
        var written = 0
        var refused = 0
        var ruled = 0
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
            let expected = structure.withSignsBeforeFractions
            if expected != structure { ruled += 1 }
            if read != expected { differ += 1 }
            #expect(read == expected, "seed \(seed): \(TreeNotation.text(tree))")
        }
        print(
            "ReadingRoundTripTests: \(written) written, \(ruled) with a fraction's sign moved before it, "
                + "\(differ) read back otherwise, \(refused) refused at writing")
        #expect(differ == 0)
        #expect(written > 3_900)
    }

    @Test func everyAnswerOfTheTrialTheTreeCanHoldReadsBack() throws {
        let answers = try StructureCodingTests.cases().filter {
            $0.name.contains(": answer") || $0.name.contains(": root")
        }
        for (name, bytes) in answers {
            let structure = try Structure(encoded: bytes)
            let tree = try ExpressionTree(writing: structure, ids: IdentitySource())
            #expect(try tree.read() == structure.withSignsBeforeFractions, "\(name)")
        }
        #expect(answers.count == 34)
    }

    @Test func everyWritableStructureOfTheFixtureReadsBack() throws {
        for (name, bytes) in try StructureCodingTests.cases() {
            let structure = try Structure(encoded: bytes)
            do {
                let tree = try ExpressionTree(writing: structure, ids: IdentitySource())
                #expect(try tree.read() == structure.withSignsBeforeFractions, "\(name)")
            } catch let refusal as WritingRefusal {
                switch structure {
                case .operation(.list, _): #expect(refusal == .listNotHeld, "\(name)")
                case .operation(.matrixOf, _): #expect(refusal == .onlyInAnAnswer, "\(name)")
                default: Issue.record("\(name) refused: \(refusal)")
                }
            }
        }
    }
}
