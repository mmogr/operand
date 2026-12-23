import EngineInterface
import ExpressionCore
import Testing

/// A limit from both sides is given by the real engine only when both sides
/// have it, each held to the values of the body on that side.
@Suite(.serialized, .timeLimit(.minutes(5)))
struct LimitFromBothSidesTests {
    private static let owner = RequestOwner(1)
    private static let infinity = #"["constant","infinity"]"#
    private static let minusInfinity = #"["mul",-1,["constant","infinity"]]"#

    private static func structure(_ expression: String) throws -> Structure {
        try Structure(encoded: Array(#"{"version":1,"expression":\#(expression)}"#.utf8))
    }

    private static func limit(_ body: String, at target: String) throws -> EngineRequest {
        EngineRequest(
            operation: .limit, expression: try structure(#"["limit",\#(body),"x",\#(target)]"#), arguments: [])
    }

    @Test func aLimitFromBothSidesIsGivenWhenBothSidesHaveItAndOtherwiseSaysWhichItIs() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        for (body, target, found) in [
            (#"["div",["sin","x"],"x"]"#, "0", "1"), (#"["div",1,["pow","x",2]]"#, "0", Self.infinity),
            (#"["pow",2,["mul",-1,["div",1,["pow","x",2]]]]"#, "0", "0"),
            // An odd root is real on both sides.
            (#"["pow","x",["div",-2,3]]"#, "0", Self.infinity), (#"["root","x",3]"#, "-8", "-2"),
        ] {
            let result = try await queue.submit(try Self.limit(body, at: target), for: Self.owner).result
            #expect(result.forms.first?.expression == (try Self.structure(found)), "\(body)")
        }
        // The sides are shown to differ.
        for body in [#"["div",["abs","x"],"x"]"#, #"["div",1,"x"]"#, #"["div",1,["root","x",3]]"#] {
            await #expect(throws: EngineError.failed(.limitDoesNotExist), "\(body)") {
                try await queue.submit(try Self.limit(body, at: "0"), for: Self.owner).result
            }
        }
        // SymPy gives |acos x| at 2 a negative limit, and ln √(x²) at −1 the
        // limit −2 from the left; that of ln(a·x) rests on the sign of a.
        for (body, target) in [
            (#"["abs",["acos","x"]]"#, "2"), (#"["ln",["sqrt",["pow","x",2]]]"#, "-1"),
            (#"["ln",["mul","a","x"]]"#, "0"),
        ] {
            await #expect(throws: EngineError.failed(.couldNotDoThis), "\(body)") {
                try await queue.submit(try Self.limit(body, at: target), for: Self.owner).result
            }
        }
    }

    @Test func aPowerOfANumberRunsTheWayItsBaseTakesItAndALimitTowardsAnInfinityIsHeldToItsBody() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let half = #"["div",1,2]"#
        for (body, target, found) in [
            // SymPy gives 2ˣ the limit ∞ towards −∞.
            (#"["pow",2,"x"]"#, Self.minusInfinity, "0"), (#"["pow",\#(half),"x"]"#, Self.minusInfinity, Self.infinity),
            (#"["div",["pow",3,"x"],["pow",2,"x"]]"#, Self.minusInfinity, "0"),
            (#"["div",["add",["pow",2,"x"],-1],"x"]"#, "0", #"["ln",2]"#),
            (#"["add",["sqrt",["add",["pow","x",2],"x"]],["mul",-1,"x"]]"#, Self.infinity, half),
            (#"["div",1,["ln","x"]]"#, Self.infinity, "0"),
        ] {
            let result = try await queue.submit(try Self.limit(body, at: target), for: Self.owner).result
            #expect(result.forms.first?.expression == (try Self.structure(found)), "\(body)")
        }
        // 2^(1/x) goes to 0 from the left of 0 and to ∞ from the right.
        await #expect(throws: EngineError.failed(.limitDoesNotExist)) {
            try await queue.submit(try Self.limit(#"["pow",2,["div",1,"x"]]"#, at: "0"), for: Self.owner).result
        }
        // SymPy gives (1 + 1/x)^(x²) the limit ∞ towards −∞, where it goes
        // to 0; ln(a·x) is not real towards ∞ for a below 0.
        for (body, target) in [
            (#"["pow",["add",1,["div",1,"x"]],["pow","x",2]]"#, Self.minusInfinity),
            (#"["ln",["mul","a","x"]]"#, Self.infinity), (#"["ln",["add","x","a"]]"#, Self.minusInfinity),
        ] {
            await #expect(throws: EngineError.failed(.couldNotDoThis), "\(body)") {
                try await queue.submit(try Self.limit(body, at: target), for: Self.owner).result
            }
        }
    }

    @Test func aBodyThatSwingsHasNoLimitAndOneThatOutgrowsEveryNumberOrNearsItsLimitSlowlyHasIt() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let turn = #"["sin",["div",1,"x"]]"#
        // 10⁻⁸, 10⁻¹⁶ and 10⁻³² are whole numbers of half turns of sin(π/x).
        for (body, target) in [
            (#"["sin",["div",["constant","pi"],"x"]]"#, "0"), (#"["mul",["decimal",1,4],\#(turn)]"#, "0"),
            (#"["div",\#(turn),"x"]"#, "0"),
            // The sides differ: ∞ from the left and −∞ from the right.
            (#"["gamma","x"]"#, "-1"),
        ] {
            await #expect(throws: EngineError.failed(.limitDoesNotExist), "\(body)") {
                try await queue.submit(try Self.limit(body, at: target), for: Self.owner).result
            }
        }
        for (body, target, found) in [
            // SymPy gives ∞ times the sign of bounds that are all above 0.
            (#"["div",["add",2,\#(turn)],["pow","x",2]]"#, "0", Self.infinity),
            // Slower than any test at 10⁻³² shows.
            (#"["root","x",7]"#, "0", "0"), (#"["pow","x",["div",1,8]]"#, "0", "0"),
            (#"["div",1,["ln","x"]]"#, "0", "0"),
            // One form whatever number a is.
            (#"["root","x",3]"#, #""a""#, #"["root","a",3]"#), (#"["sqrt",["mul","a","x"]]"#, "0", "0"),
        ] {
            let result = try await queue.submit(try Self.limit(body, at: target), for: Self.owner).result
            #expect(result.forms.first?.expression == (try Self.structure(found)), "\(body)")
        }
    }

    @Test func whereTheBodyIsRealOnOneSideAloneTheLimitIsThatSides() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        for (body, found) in [
            (#"["sqrt","x"]"#, "0"), (#"["ln","x"]"#, Self.minusInfinity), (#"["div",1,["sqrt","x"]]"#, Self.infinity),
        ] {
            let result = try await queue.submit(try Self.limit(body, at: "0"), for: Self.owner).result
            #expect(result.forms.first?.expression == (try Self.structure(found)), "\(body)")
        }
        // Towards −∞ ln x is not real, and SymPy gives ∞.
        await #expect(throws: EngineError.failed(.limitDoesNotExist)) {
            try await queue.submit(try Self.limit(#"["ln","x"]"#, at: Self.minusInfinity), for: Self.owner).result
        }
    }
}
