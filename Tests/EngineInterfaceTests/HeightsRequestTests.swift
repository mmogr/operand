import EngineInterface
import ExpressionCore
import Testing

/// The encoded form of a request for a curve's heights and of its reply.
struct HeightsRequestTests {
    private static func name(_ text: String) -> Name { Name(text)! }
    private static let nameX = name("x")

    @Test func aRequestIsWrittenInItsOneSpellingWithItsValuesInOrder() throws {
        let product = Structure.operation(.mul, [.name(Self.name("a")), .name(Self.nameX)])
        let request = HeightsRequest(
            product, of: Self.nameX, values: [Self.name("b"): -2, Self.name("a"): 0.1, Self.nameX: 7],
            at: [0.5, -1e-300, 1e300])
        #expect(
            try request.encoded()
                == Array(
                    (#"{"version":3,"sample":["mul","a","x"],"variable":"x","#
                        + #""values":[["a",0.1],["b",-2.0]],"points":[0.5,-1e-300,1e+300]}"#).utf8))
    }

    @Test func aRequestWithTooManyPointsOrOneThatIsNotFiniteHasNoEncodedForm() throws {
        let most = Array(repeating: 1.0, count: HeightsRequest.maximumPoints)
        _ = try HeightsRequest(.name(Self.nameX), of: Self.nameX, at: most).encoded()
        for points in [most + [1], [.nan], [-.infinity]] {
            #expect(throws: EngineCodingError.pointsDoNotFit) {
                try HeightsRequest(.name(Self.nameX), of: Self.nameX, at: points).encoded()
            }
        }
        #expect(throws: EngineCodingError.pointsDoNotFit) {
            try HeightsRequest(.name(Self.nameX), of: Self.nameX, values: [Self.name("a"): .nan], at: []).encoded()
        }
    }

    @Test func aRequestForPlacesInThePlaneHasASecondNameAndARiseForEachPoint() throws {
        let product = Structure.operation(.mul, [.name(Self.nameX), .name(Self.name("y"))])
        let rises = HeightsRequest.Rises(of: Self.name("y"), [1.5, -2])
        // A value for a name of either axis is left out.
        let request = HeightsRequest(
            product, of: Self.nameX, values: [Self.name("y"): 3, Self.nameX: 7, Self.name("a"): 1], at: [0.5, 1],
            upward: rises)
        #expect(
            try request.encoded()
                == Array(
                    (#"{"version":3,"sample":["mul","x","y"],"variable":"x","values":[["a",1.0]],"#
                        + #""points":[0.5,1.0],"upward":"y","rises":[1.5,-2.0]}"#).utf8))
        for wrong in [
            HeightsRequest.Rises(of: Self.nameX, [1, 2]), .init(of: Self.name("y"), [1]),
            .init(of: Self.name("y"), [1, .nan]),
        ] {
            #expect(throws: EngineCodingError.pointsDoNotFit) {
                try HeightsRequest(product, of: Self.nameX, at: [0.5, 1], upward: wrong).encoded()
            }
        }
    }

    @Test func aReplyIsOneHeightOrNoneForEachPointOrASentence() throws {
        for (text, reply) in [
            (#"{"version":3,"heights":[0.25,null,-1e-05,1e+300]}"#, HeightsReply.heights([0.25, nil, -1e-5, 1e300])),
            (#"{"version":3,"heights":[]}"#, .heights([])),
            (#"{"version":3,"failed":"cannot-be-sampled"}"#, .failed(.cannotBeSampled)),
        ] {
            #expect(try HeightsReply(encoded: Array(text.utf8)) == reply, "\(text)")
        }
        for text in [
            #"{"version":3,"heights":[0.25, null]}"#, #"{"version":3,"heights":[1e999]}"#,
            #"{"version":3,"heights":[NaN]}"#, #"{"version":3,"heights":[0.25],"checked":"no"}"#,
            #"{"version":2,"heights":[0.25]}"#, #"{"version":3,"heights":["x"]}"#,
        ] {
            #expect(throws: EngineCodingError.self, "\(text)") { try HeightsReply(encoded: Array(text.utf8)) }
        }
    }

    /// A height is never read as a result, nor a result as heights.
    @Test func neitherReplyIsReadAsTheOther() {
        let heights = Array(#"{"version":3,"heights":[0.25]}"#.utf8)
        let result = Array(#"{"version":3,"forms":[{"expression":1,"approximate":false}],"checked":"no"}"#.utf8)
        #expect(throws: EngineCodingError.self) { try EngineReply(encoded: heights) }
        #expect(throws: EngineCodingError.self) { try HeightsReply(encoded: result) }
    }
}
