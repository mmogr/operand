import Testing

@testable import ExpressionCore

/// A limit from one side is typed and drawn as a raised − or + after its
/// target, reads to a head of its own, is written back as it was typed, and
/// is spoken with its side.
struct LimitSideTests {
    private static func structure(_ expression: String) throws -> Structure {
        try Structure(encoded: StructureCodingTests.wrapped(expression))
    }

    private static func tree(_ expression: String) throws -> ExpressionTree {
        try ExpressionTree(writing: try structure(expression), ids: IdentitySource())
    }

    /// The target slot of the limit a tree holds alone.
    private static func target(of tree: ExpressionTree) throws -> Slot {
        let node = try #require(tree.root.nodes.first)
        return try #require(node.kind.slots.first { $0.role == .target }?.slot)
    }

    private static func spoken(_ structure: Structure) -> String {
        Speaker(language: .english).speak(structure).text
    }

    @Test func aTargetWithARaisedSignReadsAsTheLimitFromThatSide() throws {
        // The limit of 1/x as x approaches 0 with a raised sign.
        for (sign, head) in [("-", "limit-left"), ("+", "limit-right")] {
            let typed = try TreeNotation.tree("@lim(x;@pow(0;\(sign));@frac(1;x))")
            let read = try Self.structure(#"["\#(head)",["div",1,"x"],"x",0]"#)
            #expect(try typed.read() == read, "\(head)")
        }
        let both = try TreeNotation.tree("@lim(x;0;@frac(1;x))")
        #expect(try both.read() == (try Self.structure(#"["limit",["div",1,"x"],"x",0]"#)))
        // What is approached may be anything a target is.
        let compound = try TreeNotation.tree("@lim(x;@pow(a+1;+);x)")
        #expect(try compound.read() == (try Self.structure(#"["limit-right","x","x",["add","a",1]]"#)))
        let infinite = try TreeNotation.tree("@lim(x;@pow(∞;-);x)")
        #expect(try infinite.read() == (try Self.structure(#"["limit-left","x","x",["constant","infinity"]]"#)))
    }

    /// Targets as the power key leaves them, the sign raised over the last
    /// operand alone, each with what it approaches and how that is spoken.
    private static let typedTargets = [
        ("-@pow(2;+)", "-2", "negative 2"), ("a+@pow(1;+)", #"["add","a",1]"#, "a plus 1"),
        ("2@pow(π;+)", #"["mul",2,["constant","pi"]]"#, "2 pi"),
        ("π/@pow(2;+)", #"["div",["constant","pi"],2]"#, "pi over 2"),
        ("-@pow(∞;+)", #"["mul",-1,["constant","infinity"]]"#, "negative infinity"),
        ("1@pow(2;+)", "12", "12"), ("a-@pow(2;+)", #"["add","a",-2]"#, "a minus 2"),
        // A base that is more than one operand is one unit, as it is drawn.
        ("2@pow(b+c;+)", #"["mul",2,["add","b","c"]]"#, "2 open bracket b plus c close bracket"),
        ("a+@pow(@br(b);+)", #"["add","a","b"]"#, "a plus b"),
    ]

    @Test func aRaisedSignAfterTheLastOperandNamesTheSideForTheWholeTarget() throws {
        for (target, approached, spoken) in Self.typedTargets {
            let typed = try TreeNotation.tree("@lim(x;\(target);x)")
            let read = try Self.structure(#"["limit-right","x","x",\#(approached)]"#)
            #expect(try typed.read() == read, "\(target)")
            #expect(typed.spokenForm() == "the limit as x approaches \(spoken) from the right of x", "\(target)")
            // Written back, the sign is raised over the whole target, and
            // it reads to the same.
            let written = try ExpressionTree(writing: read, ids: IdentitySource())
            #expect(try written.read() == read, "\(target)")
            #expect(try Self.target(of: written).nodes.count == 1, "\(target)")
        }
        let left = try TreeNotation.tree("@lim(x;-@pow(2;-);@frac(1;x))")
        #expect(try left.read() == (try Self.structure(#"["limit-left",["div",1,"x"],"x",-2]"#)))
        // The row read is not the row typed, so no run of the target slot
        // is kept as a part of the line; the limit itself is.
        let negative = try TreeNotation.tree("@lim(x;-@pow(2;+);x)")
        let parts = try #require(negative.readParts()?.meanings)
        let limit = try #require(negative.root.nodes.first)
        #expect(parts[Selection(slot: .root, range: 0..<1)] == (try Self.structure(#"["limit-right","x","x",-2]"#)))
        #expect(parts.keys.allSatisfy { $0.slot != .slot(.target, template: limit.id) })
    }

    @Test func aPowerThatIsNotARaisedSignAloneIsReadAsAPower() throws {
        let squared = try TreeNotation.tree("@lim(x;@pow(a;2);x)")
        #expect(try squared.read() == (try Self.structure(#"["limit","x","x",["pow","a",2]]"#)))
        // A sign raised over nothing, one with more after it or beside it,
        // another operator raised, and nothing raised.
        for row in [
            "@lim(x;@pow(;+);x)", "@lim(x;@pow(0;+1+);x)", "@lim(x;@pow(0;+)+1;x)", "@lim(x;@pow(0;*);x)",
            "@lim(x;@pow(0;);x)", "@lim(x;2@pow(;+);x)", "@lim(x;2+@pow(;-);x)", "@lim(x;+@pow(2;+);x)",
            "@lim(x;2*@pow(b+;+);x)", "@lim(x;a=@pow(2;+);x)",
        ] {
            #expect(throws: ReadingRefusal.self, "\(row)") { try TreeNotation.tree(row).read() }
        }
        // Outside a limit's target a raised sign reads as nothing.
        #expect(throws: ReadingRefusal.self) { try TreeNotation.tree("@pow(0;+)").read() }
        #expect(throws: ReadingRefusal.self) { try TreeNotation.tree("@lim(x;0;@pow(x;+))").read() }
    }

    @Test func aLimitFromOneSideIsWrittenWithItsRaisedSignAndReadsBack() throws {
        for (head, sign) in [("limit-left", NodeKind.minus), ("limit-right", .plus)] {
            for approached in ["0", #""a""#, #"["add","a",1]"#, "-2", #"["div",1,2]"#, #"["constant","pi"]"#] {
                let structure = try Self.structure(#"["\#(head)",["div",1,"x"],"x",\#(approached)]"#)
                let tree = try ExpressionTree(writing: structure, ids: IdentitySource())
                #expect(try tree.read() == structure, "\(head) \(approached)")
                let target = try Self.target(of: tree)
                #expect(target.sidedTarget?.side == (head == "limit-left" ? .left : .right))
                guard case .power(_, let exponent)? = target.nodes.first?.kind else {
                    Issue.record("the target holds no power")
                    continue
                }
                #expect(exponent.nodes.map(\.kind) == [sign])
            }
        }
        // From both sides it is written with no sign, as it always was.
        let both = try Self.tree(#"["limit",["div",1,"x"],"x",0]"#)
        #expect(try Self.target(of: both).nodes.map(\.kind) == [.digit(Digit(0)!)])
        #expect(try Self.target(of: both).sidedTarget == nil)
    }

    @Test func aLimitFromOneSideIsSpokenWithItsSideFromTheTreeAndFromTheStructure() throws {
        let right = try Self.structure(#"["limit-right",["div",1,"x"],"x",0]"#)
        let left = try Self.structure(#"["limit-left",["add",["div",1,"x"],1],"x",["add","a",1]]"#)
        let both = try Self.structure(#"["limit",["div",1,"x"],"x",0]"#)
        // A body that is one letter needs no end word.
        let short = try Self.structure(#"["limit-left","x","x",0]"#)
        let spoken = [
            "the limit as x approaches 0 from the right of 1 over x, end limit",
            "the limit as x approaches a plus 1 from the left of 1 over x plus 1, end limit",
            "the limit as x approaches 0 of 1 over x, end limit",
            "the limit as x approaches 0 from the left of x",
        ]
        for (structure, text) in zip([right, left, both, short], spoken) {
            #expect(Self.spoken(structure) == text)
            #expect(try ExpressionTree(writing: structure, ids: IdentitySource()).spokenForm() == text)
        }
    }

    @Test func aLimitFromOneSideThatDoesNotReadIsSpokenWithItsSideSlotBySlot() throws {
        // With its body still empty the row does not read.
        let typed = try TreeNotation.tree("@lim(x;@pow(0;+);)")
        #expect(throws: ReadingRefusal.self) { try typed.read() }
        #expect(typed.spokenForm() == "the limit as x approaches 0 from the right of empty")
    }

    @Test func eachHeadOfALimitKnowsItsSide() throws {
        #expect(Head.limitFromLeft.isLimit && Head.limitFromRight.isLimit && Head.limit.isLimit && !Head.sum.isLimit)
        #expect(Head.limitFromLeft.limitSide == .left && Head.limitFromRight.limitSide == .right)
        #expect(Head.limit.limitSide == nil)
        #expect(LimitSide.left.head == .limitFromLeft && LimitSide.right.head == .limitFromRight)
    }
}
