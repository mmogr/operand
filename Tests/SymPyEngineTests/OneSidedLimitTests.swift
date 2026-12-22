import EngineInterface
import ExpressionCore
import Testing

/// A limit asked for from the left or from the right is worked out on that
/// side by the real engine, and one from both sides as it was.
@Suite(.serialized, .timeLimit(.minutes(5)))
struct OneSidedLimitTests {
    private static let owner = RequestOwner(1)
    private static let infinity = #"["constant","infinity"]"#
    private static let minusInfinity = #"["mul",-1,["constant","infinity"]]"#
    /// ∛x, whose limit is asked for at −8.
    private static let cubeRootAtMinusEight = #"["root","x",3]"#

    private static func structure(_ expression: String) throws -> Structure {
        try Structure(encoded: Array(#"{"version":1,"expression":\#(expression)}"#.utf8))
    }

    private static func limit(_ head: String, _ body: String, at target: String = "0") throws -> EngineRequest {
        EngineRequest(
            operation: .limit, expression: try structure(#"["\#(head)",\#(body),"x",\#(target)]"#), arguments: [])
    }

    @Test func aLimitFromOneSideIsTheLimitOnThatSide() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let reciprocal = #"["div",1,"x"]"#
        let sign = #"["div",["abs","x"],"x"]"#
        for (head, body, found) in [
            ("limit-right", reciprocal, Self.infinity), ("limit-left", reciprocal, Self.minusInfinity),
            ("limit-right", sign, "1"), ("limit-left", sign, "-1"),
            ("limit-left", #"["tan","x"]"#, Self.infinity), ("limit-right", #"["div",["sin","x"],"x"]"#, "1"),
            // An odd root is the real root on the side asked for.
            ("limit-left", #"["div",1,["root","x",3]]"#, Self.minusInfinity),
            ("limit-left", Self.cubeRootAtMinusEight, "-2"),
        ] {
            let target =
                body == #"["tan","x"]"#
                ? #"["div",["constant","pi"],2]"# : body == Self.cubeRootAtMinusEight ? "-8" : "0"
            let result = try await queue.submit(try Self.limit(head, body, at: target), for: Self.owner).result
            #expect(
                result == EngineResult(EngineResult.Form(try Self.structure(found)), check: .unchecked),
                "\(head) \(body)")
        }
    }

    @Test func aLimitWithNoValueOnItsSideSaysSoAndOneFromBothSidesIsAnsweredAsItWas() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        // ln x is not real below 0, and sin(1/x) settles on neither side.
        for (head, body) in [
            ("limit-left", #"["ln","x"]"#), ("limit-right", #"["sin",["div",1,"x"]]"#), ("limit", #"["div",1,"x"]"#),
            ("limit", #"["div",["abs","x"],"x"]"#),
        ] {
            await #expect(throws: EngineError.failed(.limitDoesNotExist), "\(head) \(body)") {
                try await queue.submit(try Self.limit(head, body), for: Self.owner).result
            }
        }
        // SymPy gives ln √(x²) the limit −2 at −1 from the left, where it is
        // 0, and the limit of ln(a·x) at 0 rests on the sign of a.
        for (head, body, target) in [
            ("limit-left", #"["ln",["sqrt",["pow","x",2]]]"#, "-1"), ("limit-right", #"["ln",["mul","a","x"]]"#, "0"),
        ] {
            await #expect(throws: EngineError.failed(.couldNotDoThis), "\(head) \(body)") {
                try await queue.submit(try Self.limit(head, body, at: target), for: Self.owner).result
            }
        }
        // At ∞ there are numbers on the left alone.
        let atInfinity = try await queue.submit(
            try Self.limit("limit-left", #"["div",1,"x"]"#, at: Self.infinity), for: Self.owner
        ).result
        #expect(atInfinity.forms.first?.expression == (try Self.structure("0")))
        await #expect(throws: EngineError.failed(.couldNotDoThis)) {
            try await queue.submit(try Self.limit("limit-right", #"["div",1,"x"]"#, at: Self.infinity), for: Self.owner)
                .result
        }
        let both = try await queue.submit(try Self.limit("limit", #"["div",1,["pow","x",2]]"#), for: Self.owner).result
        #expect(both.forms.first?.expression == (try Self.structure(Self.infinity)))
    }
}
