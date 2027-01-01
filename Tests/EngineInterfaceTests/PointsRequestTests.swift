import EngineInterface
import ExpressionCore
import Testing

/// The encoded form of a request for the points marked on a curve and of its
/// reply.
struct PointsRequestTests {
    private static let nameX = Name("x")!
    private static let line = Structure.name(nameX)

    @Test func aRequestIsWrittenInItsOneSpelling() throws {
        let square = Structure.operation(.pow, [Self.line, .whole(WholeNumber(digits: "2")!)])
        #expect(
            try PointsRequest(square, of: Self.nameX, in: [-1.5..<0, 0.1..<1e300]).encoded()
                == Array(
                    (#"{"version":6,"points":["pow","x",2],"variable":"x","#
                        + #""places":[[-1.5,0.0],[0.1,1e+300]]}"#).utf8))
        #expect(
            try PointsRequest(Self.line, of: Self.nameX, in: []).encoded()
                == Array(#"{"version":6,"points":"x","variable":"x","places":[]}"#.utf8))
        #expect(
            try PointsRequest(square, meeting: Self.line, of: Self.nameX, in: [0..<1], solving: .roots).encoded()
                == Array(
                    (#"{"version":6,"points":["pow","x",2],"meets":"x","variable":"x","#
                        + #""places":[[0.0,1.0]],"solved":"roots"}"#).utf8))
        for solving in PointsRequest.Solving.allCases {
            #expect(
                try PointsRequest(Self.line, of: Self.nameX, in: [0..<1], solving: solving).encoded()
                    == Array(
                        #"{"version":6,"points":"x","variable":"x","places":[[0.0,1.0]],"solved":"\#(solving)"}"#.utf8))
        }
    }

    @Test func placesThatAreTooManyOrEmptyOrNotFiniteOrOverlapHaveNoEncodedForm() throws {
        let most = (0..<PointsRequest.maximumPlaces).map { Double($0)..<Double($0 + 1) }
        _ = try PointsRequest(Self.line, of: Self.nameX, in: most).encoded()
        for places in [most + [100..<101], [1..<1], [0..<(.infinity)], [0..<2, 1..<3], [2..<3, 0..<1]] {
            #expect(throws: EngineCodingError.placesDoNotFit, "\(places)") {
                try PointsRequest(Self.line, of: Self.nameX, in: places).encoded()
            }
        }
    }

    @Test func aReplyIsThePointsAndHowManyPlacesWereLookedInOrASentence() throws {
        let text =
            #"{"version":6,"looked":2,"points":["#
            + #"{"kinds":["root","minimum"],"across":{"forms":[{"expression":0,"approximate":false}],"#
            + #""checked":"symbolically"},"height":{"forms":[{"expression":0,"approximate":false}],"#
            + #""checked":"symbolically"}},"#
            + #"{"kinds":["maximum"],"across":{"forms":[{"expression":["decimal",15,1],"approximate":true}],"#
            + #""checked":"numerically"},"height":null}]}"#
        let zero = EngineResult(.init(.whole(WholeNumber(digits: "0")!)), check: .symbolic)
        let decimal = try Structure(encoded: Array(#"{"version":1,"expression":["decimal",15,1]}"#.utf8))
        let across = EngineResult(.init(decimal, isApproximate: true), check: .numeric)
        #expect(
            try PointsReply(encoded: Array(text.utf8))
                == .found(
                    FoundPoints(
                        [
                            CurvePoint([.root, .minimum], across: zero, height: zero),
                            CurvePoint([.maximum], across: across, height: nil),
                        ], looked: 2)))
        #expect(
            try PointsReply(encoded: Array(#"{"version":6,"failed":"cannot-be-marked"}"#.utf8))
                == .failed(.cannotBeMarked))
        #expect(
            try PointsReply(encoded: Array(#"{"version":6,"looked":0,"points":[]}"#.utf8))
                == .found(FoundPoints([], looked: 0)))
        #expect(
            try PointsReply(encoded: Array(#"{"version":6,"looked":3,"same":[0,2],"points":[]}"#.utf8))
                == .found(FoundPoints([], looked: 3, same: [0, 2])))
    }

    @Test func aReplyInAnyOtherSpellingIsRefused() {
        let zero = #"{"forms":[{"expression":0,"approximate":false}],"checked":"symbolically"}"#
        for text in [
            #"{"version":6,"looked":-1,"points":[]}"#, #"{"version":6,"points":[],"looked":1}"#,
            #"{"version":6,"looked":1.0,"points":[]}"#, #"{"version":6,"looked":1,"points":[null]}"#,
            #"{"version":6,"looked":1,"points":[{"kinds":[],"across":\#(zero),"height":null}]}"#,
            #"{"version":6,"looked":1,"points":[{"kinds":["pole"],"across":\#(zero),"height":null}]}"#,
            #"{"version":6,"looked":1,"points":[{"kinds":["root"],"across":null,"height":null}]}"#,
            #"{"version":6,"looked":1,"points":[{"kinds":["root"],"across":\#(zero),"height":0.5}]}"#,
            #"{"version":6,"looked":1,"same":[1],"points":[]}"#, #"{"version":6,"looked":1,"same":null,"points":[]}"#,
            #"{"version":6,"heights":[0.25]}"#, #"{"version":2,"looked":1,"points":[]}"#,
        ] {
            #expect(throws: EngineCodingError.self, "\(text)") { try PointsReply(encoded: Array(text.utf8)) }
        }
    }

    /// A coordinate is a number. One given as anything else is refused with its reply, though
    /// its decimal comes after it, as nothing could be shown of it.
    @Test func aReplyWithACoordinateThatIsNoNumberIsRefused() throws {
        let zero = #"{"forms":[{"expression":0,"approximate":false}],"checked":"symbolically"}"#
        func reply(across: String, height: String) -> [UInt8] {
            Array(
                #"{"version":6,"looked":1,"points":[{"kinds":["root"],"across":\#(across),"height":\#(height)}]}"#.utf8)
        }
        func coordinate(_ exact: String) -> String {
            #"{"forms":[{"expression":\#(exact),"approximate":false},"#
                + #"{"expression":["decimal",15,1],"approximate":true}],"checked":"symbolically"}"#
        }
        #expect(throws: Never.self) {
            try PointsReply(encoded: reply(across: coordinate(#"["sqrt",2]"#), height: zero))
        }
        for odd in [
            #"["lt","x",1]"#, #"["eq","x",1]"#, #"["system",["eq","x",1],["eq","y",1]]"#,
            #"["constant","whole-number"]"#, #"["list",1,2]"#, #"["matrix",[1]]"#,
        ] {
            for bytes in [reply(across: coordinate(odd), height: zero), reply(across: zero, height: coordinate(odd))] {
                #expect(throws: EngineCodingError.self, "\(odd)") { try PointsReply(encoded: bytes) }
            }
        }
    }
}
