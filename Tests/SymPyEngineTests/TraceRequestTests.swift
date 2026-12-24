import EngineInterface
import ExpressionCore
import Testing

/// The height a trace shows, from the real engine: where the doubles a curve
/// is drawn from are far from the value, where they miss a point, and where
/// the engine has no digits to give.
@Suite(.serialized, .timeLimit(.minutes(5)))
struct TraceRequestTests {
    /// The height of `expression` at `units` × 10^−`scale`, as it is shown:
    /// "≈ 0.5", "none" or "not known".
    private static func height(
        _ expression: String, at units: Int, scale: Int, within limit: Duration = .seconds(60)
    ) async throws -> String {
        let digits = String(units.magnitude)
        let number = Structure.decimal(WholeNumber(digits: digits, isNegative: units < 0)!, scale: scale)
        let request = TraceRequest(
            try HeightsTests.structure(expression), of: HeightsTests.nameX, at: number,
            near: Double("\(units)e-\(scale)")!, hair: 1e-6)
        // The queue waits for the engine to have loaded, which the app starts.
        await EngineContractTests.engine.load()
        let queue = EngineQueue(EngineContractTests.engine)
        let window = await queue.window(for: RequestOwner(1), to: .tracing)
        switch try await queue.trace(request, in: window, within: limit, on: ContinuousClock()) {
        case .found(.value(let height, let isApproximate)): return (isApproximate ? "≈ " : "") + height.number
        case .found(.noValue): return "none"
        case .found(.notKnown): return "not known"
        case .outOfTime, .interrupted: return "given up"
        }
    }

    private static let euler = #"["constant","e"]"#
    private static let difference = #"["add",["cosh","x"],["mul",-1,["sinh","x"]]]"#

    /// The double at each is 0.985, 0.49999999696, 0 and 0. The last is
    /// e^(−400.5), whose terms are the same for 174 digits.
    @Test func theDigitsAreTheValuesWhereTheDoublesAreNot() async throws {
        #expect(try await Self.height(#"["sin",["pow","x",50]]"#, at: 3127, scale: 3) == "≈ 0.6741720191")
        let versine = #"["div",["add",1,["mul",-1,["cos","x"]]],["pow","x",2]]"#
        #expect(try await Self.height(versine, at: 1, scale: 4) == "≈ 0.4999999996")
        let one = #"["add",["pow",\#(Self.euler),"x"],1,["mul",-1,["pow",\#(Self.euler),"x"]]]"#
        #expect(try await Self.height(one, at: 405, scale: 1) == "1")
        #expect(try await Self.height(Self.difference, at: 4005, scale: 1) == "≈ 1.161609079×10^-174")
    }

    @Test func aWholeValueIsNotMarkedAndOneCutShortIs() async throws {
        #expect(try await Self.height(#"["pow","x",2]"#, at: 12, scale: 1) == "1.44")
        #expect(try await Self.height(#"["div",1,"x"]"#, at: -3, scale: 0) == "≈ -0.3333333333")
        #expect(try await Self.height(#"["root","x",3]"#, at: -8, scale: 0) == "-2")
    }

    /// √(x − 0.1 − 0.2) at 0.3 has no double, and e^x at 800.1 one too large.
    @Test func aPointTheDoublesMissIsFound() async throws {
        let root = #"["sqrt",["add","x",["decimal",-1,1],["decimal",-2,1]]]"#
        #expect(try await Self.height(root, at: 3, scale: 1) == "0")
        #expect(try await Self.height(#"["pow",\#(Self.euler),"x"]"#, at: 8001, scale: 1) == "≈ 3.013109889×10^347")
    }

    @Test func whereTheCurveHasNoPointThereIsNoValue() async throws {
        for (expression, number) in [
            (#"["div",1,"x"]"#, 0), (#"["div",["pow","x",2],"x"]"#, 0), (#"["ln","x"]"#, 0), (#"["ln","x"]"#, -1),
            (#"["pow",["sqrt","x"],2]"#, -4), (#"["sqrt","x"]"#, -2),
        ] {
            #expect(try await Self.height(expression, at: number, scale: 0) == "none", "\(expression) at \(number)")
        }
        let pole = #"["div",1,["add","x",["decimal",-1,1],["decimal",-2,1]]]"#
        #expect(try await Self.height(pole, at: 3, scale: 1) == "none")
    }

    /// The first is e^(−4005), whose digits cancel past those the engine
    /// works to. The second has some 60 million.
    @Test func aHeightTheEngineCannotGiveIsNotKnown() async throws {
        #expect(try await Self.height(Self.difference, at: 4005, scale: 0) == "not known")
        #expect(try await Self.height(#"["pow","x",10000000]"#, at: 1_000_001, scale: 6) == "not known")
        #expect(try await Self.height(#"["besselj",0,"x"]"#, at: 1, scale: 0) == "not known")
    }

    /// 1.001^(10!) has 11 million digits, which its exponent hides from the
    /// count made before the engine is asked. The engine makes no such
    /// number: it works the power out in decimals alone.
    @Test func aPowerThatIsNotCountedIsWorkedOutInDecimalsAlone() async throws {
        let power = #"["pow","x",["factorial",10]]"#
        #expect(try await Self.height(power, at: 1001, scale: 3) == "≈ 1.514805773×10^1575")
        #expect(try await Self.height(#"["pow","x",2]"#, at: 12, scale: 1) == "1.44")
    }
}
