import EngineInterface
import ExpressionCore
import Testing

/// A curve's heights through the real engine, and how long they take.
@Suite(.serialized, .timeLimit(.minutes(5)))
struct HeightsTests {
    static let nameX = Name("x")!

    static func structure(_ expression: String) throws -> Structure {
        try Structure(encoded: Array(#"{"version":1,"expression":\#(expression)}"#.utf8))
    }

    @Test func theHeightsAreTheRealValuesAndAPointWithNoneHasNone() async throws {
        let engine = EngineContractTests.engine
        for (expression, heights) in [
            (#"["pow",["sqrt","x"],2]"#, [-4: nil, 4: 4]), (#"["root","x",3]"#, [-8: -2, 8: 2]),
            (#"["div",1,"x"]"#, [0: nil, 0.5: 2]), (#"["log","x"]"#, [-1: nil, 1_000: 3]),
            (#"["sin",["degrees","x"]]"#, [90: 1, 0: 0]), (#"["pow",["constant","e"],"x"]"#, [1e4: nil, 0: 1]),
        ] as [(String, KeyValuePairs<Double, Double?>)] {
            let found = try await engine.heights(
                HeightsRequest(try Self.structure(expression), of: Self.nameX, at: heights.map(\.key)))
            #expect(found.count == heights.count, "\(expression)")
            for (value, expected) in zip(found, heights.map(\.value)) {
                #expect((value == nil) == (expected == nil), "\(expression)")
                #expect(abs((value ?? 0) - (expected ?? 0)) < 1e-14, "\(expression)")
            }
        }
    }

    /// The numbers cross as text, in digits enough to read back the same.
    @Test func everyDoubleCrossesAndComesBackTheSame() async throws {
        var bits: UInt64 = 0x9E37_79B9_7F4A_7C15
        var points = [
            0, -0.0, .leastNonzeroMagnitude, .greatestFiniteMagnitude, .leastNormalMagnitude, 1e15, 1e16, 1e17,
        ]
        while points.count < HeightsRequest.maximumPoints {
            bits = bits &* 0x5851_F42D_4C95_7F2D &+ 0x1405_7B7E_F767_814F
            let value = Double(bitPattern: bits ^ (bits >> 29))
            if value.isFinite { points.append(value) }
        }
        let found = try await EngineContractTests.engine.heights(
            HeightsRequest(.name(Self.nameX), of: Self.nameX, at: points))
        #expect(found.map { $0?.bitPattern } == points.map(\.bitPattern))
    }

    @Test func whatCannotBeSampledSaysSoAndTheEngineTakesTheNext() async throws {
        let engine = EngineContractTests.engine
        for expression in [#"["sum","k","k",1,"x"]"#, #"["besselj",0,"x"]"#, #"["f","x"]"#, #""y""#] {
            await #expect(throws: EngineError.failed(.cannotBeSampled), "\(expression)") {
                try await engine.heights(HeightsRequest(try Self.structure(expression), of: Self.nameX, at: [1]))
            }
        }
        #expect(try await engine.heights(HeightsRequest(.name(Self.nameX), of: Self.nameX, at: [1])) == [1])
    }

    /// The reading ADR 0006's amendment gives: 1,000 points, asked for and
    /// given back, warm. `make test-engine` prints it; no test holds it, as
    /// a busy machine makes it longer.
    @Test func theTimeForAThousandPointsIsRead() async throws {
        let engine = EngineContractTests.engine
        let points = (0..<1_000).map { -10 + 20 * Double($0) / 999 }
        for (name, expression) in [
            ("sin(ax)", #"["sin",["mul","a","x"]]"#),
            (
                "(x³−3x+1)/(x²+1)·e^(−x²/4)·sin 3x",
                #"["mul",["div",["add",["pow","x",3],["mul",-3,"x"],1],["add",["pow","x",2],1]],"#
                    + #"["pow",["constant","e"],["div",["mul",-1,["pow","x",2]],4]],["sin",["mul",3,"x"]]]"#
            ),
        ] {
            let request = HeightsRequest(
                try Self.structure(expression), of: Self.nameX, values: [Name("a")!: 1.7], at: points)
            var times: [Duration] = []
            for _ in 0..<51 {
                times.append(try await ContinuousClock().measure { _ = try await engine.heights(request) })
            }
            // The first is not warm.
            let warm = times.dropFirst().sorted()
            Self.record("1,000 points of \(name), warm: median \(Self.text(warm[25])), slowest \(Self.text(warm[49]))")
        }
    }

    /// Keeps a reading in the result bundle, for scripts/test_engine.sh to
    /// print.
    static func record(_ reading: String) {
        Attachment.record(reading + "\n", named: "reading.txt")
    }

    static func text(_ time: Duration) -> String {
        "\(Int(time / .microseconds(1))) µs"
    }
}
