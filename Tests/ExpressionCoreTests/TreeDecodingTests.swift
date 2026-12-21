import Testing

@testable import ExpressionCore

/// The reader refuses what it does not know, plainly, and never reads a
/// tree as something close to what was written.
struct TreeDecodingTests {
    private func read(_ root: String, version: Int = 1) throws(TreeDecodingError) -> ExpressionTree {
        try ExpressionTree(encoded: Array(#"{"version":\#(version),"root":\#(root)}"#.utf8))
    }

    private func refusal(_ root: String, version: Int = 1) -> TreeDecodingError? {
        do {
            _ = try read(root, version: version)
            return nil
        } catch {
            return error
        }
    }

    @Test func aWellWrittenTreeReads() throws {
        #expect(try read(#"[{"id":1,"kind":"digit","digit":7}]"#) == TreeNotation.tree("7"))
    }

    @Test func aLaterVersionIsRefusedBeforeAnythingInItIsRead() {
        #expect(refusal(#"[{"id":1,"kind":"matrix"}]"#, version: 2) == .unsupportedVersion(2))
        #expect(refusal("[]", version: 0) == .unsupportedVersion(0))
    }

    @Test func aKindThisVersionDoesNotHaveIsRefused() {
        #expect(refusal(#"[{"id":1,"kind":"matrix","cells":[]}]"#) == .unknownKind("matrix"))
    }

    @Test func aKeyTheVersionDoesNotHaveIsRefused() {
        #expect(
            refusal(#"[{"id":1,"kind":"digit","digit":1,"colour":"red"}]"#)
                == .unexpectedKey("colour", place: "digit"))
        let outside = #"{"version":1,"root":[],"comment":"x"}"#
        #expect(throws: TreeDecodingError.unexpectedKey("comment", place: "tree")) {
            try ExpressionTree(encoded: Array(outside.utf8))
        }
    }

    @Test func aSlotTheKindDoesNotHaveIsRefused() {
        let fraction = #"[{"id":1,"kind":"fraction","numerator":[],"denominator":[],"exponent":[]}]"#
        #expect(refusal(fraction) == .unexpectedKey("exponent", place: "fraction"))
        #expect(
            refusal(#"[{"id":1,"kind":"decimalPoint","digit":1}]"#)
                == .unexpectedKey("digit", place: "decimalPoint"))
    }

    @Test func aSlotTheKindAlwaysHasIsRequired() {
        #expect(
            refusal(#"[{"id":1,"kind":"fraction","numerator":[]}]"#)
                == .missingSlot("denominator", kind: "fraction")
        )
        #expect(refusal(#"[{"id":1,"kind":"root","index":[]}]"#) == .missingSlot("radicand", kind: "root"))
    }

    @Test func anIntegralWithOneLimitIsRefused() {
        let integral = #"[{"id":1,"kind":"integral","lowerLimit":[],"integrand":[],"variable":[]}]"#
        #expect(refusal(integral) == .oneLimit)
    }

    @Test func aDigitOutsideZeroToNineIsRefused() {
        #expect(refusal(#"[{"id":1,"kind":"digit","digit":10}]"#) == .invalidDigit(10))
        #expect(refusal(#"[{"id":1,"kind":"digit","digit":-1}]"#) == .invalidDigit(-1))
    }

    @Test func aNameThatIsNotLettersIsRefused() {
        #expect(refusal(#"[{"id":1,"kind":"name","name":"x y"}]"#) == .invalidName("x y"))
        #expect(refusal(#"[{"id":1,"kind":"function","name":"","argument":[]}]"#) == .invalidName(""))
    }

    @Test func aConstantThisVersionDoesNotHaveIsRefused() {
        #expect(refusal(#"[{"id":1,"kind":"constant","constant":"tau"}]"#) == .unknownConstant("tau"))
        #expect(refusal(#"[{"id":1,"kind":"constant"}]"#) == .unreadable)
    }

    @Test func aRepeatedIdentityIsRefused() {
        let twice = #"[{"id":1,"kind":"brackets","contents":[{"id":1,"kind":"name","name":"x"}]}]"#
        #expect(refusal(twice) == .malformed(.repeatedIdentity(NodeID(1))))
    }

    @Test func whatIsMissingOrOfTheWrongTypeIsRefused() {
        for root in [
            #"[{"kind":"digit","digit":1}]"#, #"[{"id":1,"digit":1}]"#, #"[{"id":1,"kind":"digit"}]"#,
            #"[{"id":1.5,"kind":"decimalPoint"}]"#, #"[{"id":1,"kind":"root","index":null,"radicand":[]}]"#,
            #"[{"id":1,"kind":"brackets","contents":{}}]"#, #"{}"#, #"["#,
        ] {
            #expect(refusal(root) == .unreadable, "\(root)")
        }
        #expect(throws: TreeDecodingError.unreadable) { try ExpressionTree(encoded: Array(#"{"root":[]}"#.utf8)) }
        #expect(throws: TreeDecodingError.unreadable) { try ExpressionTree(encoded: []) }
    }

    @Test func anIdentityOutsideItsRangeIsRefused() throws {
        for id in [0, -1, NodeID.maximum + 1, Int.max] {
            #expect(refusal(#"[{"id":\#(id),"kind":"plus"}]"#) == .malformed(.identityOutOfRange(NodeID(id))), "\(id)")
        }
        #expect(try read(#"[{"id":\#(NodeID.maximum),"kind":"plus"}]"#).root.nodes.first?.id == NodeID(NodeID.maximum))
        #expect(try read(#"[{"id":1,"kind":"plus"}]"#).root.nodes.first?.id == NodeID(1))
    }

    @Test func theFirstKeyNotOfTheKindIsTheOneNamed() {
        #expect(refusal(#"[{"id":1,"kind":"plus","zeta":[],"alpha":[]}]"#) == .unexpectedKey("alpha", place: "plus"))
        let extras = NodeParts(tag: .plus, payload: .nothing, slots: [(.variable, Slot()), (.base, Slot())])
        #expect(throws: TreeDecodingError.unexpectedKey("base", place: "plus")) { try NodeKind(extras) }
    }

    @Test func partsThatDisagreeWithTheirKindAreRefused() {
        let twice = NodeParts(tag: .brackets, payload: .nothing, slots: [(.contents, Slot()), (.contents, Slot())])
        #expect(throws: TreeDecodingError.unexpectedKey("contents", place: "brackets")) { try NodeKind(twice) }
        let digitless = NodeParts(tag: .digit, payload: .nothing, slots: [])
        #expect(throws: TreeDecodingError.payloadNotOfKind("digit")) { try NodeKind(digitless) }
        let named = NodeParts(tag: .plus, payload: .name(Name("x")!), slots: [])
        #expect(throws: TreeDecodingError.payloadNotOfKind("plus")) { try NodeKind(named) }
    }
}
