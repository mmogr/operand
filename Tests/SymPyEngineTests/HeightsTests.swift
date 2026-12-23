import EngineInterface
import ExpressionCore
import TestSupport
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
            // A slider at 0.2 gives x^a the exact fraction, as a double has
            // no real root to take left of 0.
            (#"["pow","x",["div",1,5]]"#, [-1: -1, 1: 1]),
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

    /// The most a curve asks for, 2,000 points in 13 calls, each with a turn
    /// of its own in the queue.
    @Test func theTimeForAWholeCurveIsRead() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let sine = try Self.structure(#"["sin",["mul","a","x"]]"#)
        let calls = Array(repeating: 400, count: 1) + Array(repeating: 133, count: 11) + [137]
        #expect(calls.count == 13 && calls.reduce(0, +) == HeightsRequest.maximumPoints)
        var times: [Duration] = []
        for _ in 0..<51 {
            times.append(
                try await ContinuousClock().measure {
                    let window = await queue.window(for: RequestOwner(1))
                    for count in calls {
                        let points = (0..<count).map { Double($0) / 10 }
                        _ = try await queue.heights(
                            HeightsRequest(sine, of: Self.nameX, values: [Name("a")!: 1.7], at: points),
                            in: window)
                    }
                })
        }
        let warm = times.dropFirst().sorted()
        Self.record(
            "2,000 points of sin(ax) in 13 calls through the queue, warm: median \(Self.text(warm[25])), "
                + "slowest \(Self.text(warm[49]))")
    }

    /// Places in the plane are read as heights are, and the time for the most
    /// one call may ask for is read.
    @Test func placesInThePlaneHaveTheirValuesAndTheTimeIsRead() async throws {
        let engine = EngineContractTests.engine
        let nameY = Name("y")!
        func values(_ expression: String, _ across: [Double], _ rises: [Double]) async throws -> [Double?] {
            try await engine.heights(
                HeightsRequest(
                    try Self.structure(expression), of: Self.nameX, at: across, upward: .init(of: nameY, rises)))
        }
        #expect(try await values(#"["add",["div","x","y"],-1]"#, [1, 3, 1], [4, -2, 0]) == [-0.75, -2.5, nil])
        #expect(try await values(#"["root","x","y"]"#, [-8, 9], [3, 2]) == [-2, 3])
        let across = (0..<HeightsRequest.maximumPoints).map { -10 + Double($0) / 100 }
        for (name, expression) in [
            ("x² + y² − 4", #"["add",["pow","x",2],["pow","y",2],-4]"#),
            ("sin x − sin y", #"["add",["sin","x"],["mul",-1,["sin","y"]]]"#),
        ] {
            var times: [Duration] = []
            for _ in 0..<51 {
                times.append(
                    try await ContinuousClock().measure { _ = try await values(expression, across, across.reversed()) })
            }
            let warm = times.dropFirst().sorted()
            Self.record("2,000 places of \(name), warm: median \(Self.text(warm[25])), slowest \(Self.text(warm[49]))")
        }
    }

    /// The engine takes as many places as `maximumPlaces` says it does, up to the
    /// expression of 1,000 nodes that a curve by its heights may have.
    @Test func theMostPlacesOfALongExpressionAreAnswered() async throws {
        let engine = EngineContractTests.engine
        let row = Structure.function(Name("sin")!, [.name(Self.nameX)])
        func request(_ sum: Structure, of count: Int) -> HeightsRequest {
            HeightsRequest(
                sum, of: Self.nameX, at: Array(repeating: 0, count: count),
                upward: .init(of: Name("y")!, Array(repeating: 1, count: count)))
        }
        for (terms, most) in [(99, 2_000), (100, 1_990), (150, 1_328), (499, 400)] {
            let sum = Structure.operation(.add, Array(repeating: row, count: terms))
            #expect(sum.nodeCount == 1 + 2 * terms && HeightsRequest.maximumPlaces(of: sum) == most)
            #expect(try await engine.heights(request(sum, of: most)) == Array(repeating: 0, count: most))
            guard most < HeightsRequest.maximumPoints else { continue }
            await #expect(throws: EngineError.failed(.tooLarge), "\(terms)") {
                try await engine.heights(request(sum, of: most + 1))
            }
        }
        let longest = Structure.operation(.add, Array(repeating: row, count: 500))
        await #expect(throws: EngineError.failed(.tooLarge)) { try await engine.heights(request(longest, of: 400)) }
    }

    @Test func aLineAskedForWhileACurveIsSampledHasItsResultAndTheCurveItsHeights() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let example = ExampleRequest.all[0]
        for _ in 0..<20 {
            async let heights = queue.heights(
                HeightsRequest(.name(Self.nameX), of: Self.nameX, at: [1, 2]), in: queue.window(for: RequestOwner(1)))
            let line = await queue.submit(example.request, for: RequestOwner(2))
            #expect(try await line.result == example.result)
            #expect(try await heights == [1, 2])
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
