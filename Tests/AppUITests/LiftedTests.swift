import Editor
import Graph
import SwiftUI
import TestSupport
import Testing

/// The two things that are lifted in the app, a line and a marked point, are
/// told apart before one is dropped, so no place that takes the one shows that
/// it takes the other.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct LiftedTests {
    @Test func aLineAndAPointAreNeverTakenForEachOther() async throws {
        let line = LiftedLine(1)
        let point = try #require(LiftedPoint(try await SessionPointsTests.marked()))
        #expect(try Carried.read(line, as: LiftedLine.self) == line)
        #expect(try Carried.read(point, as: LiftedPoint.self) == point)
        #expect(throws: DecodingError.self) { try Carried.read(line, as: LiftedPoint.self) }
        #expect(throws: DecodingError.self) { try Carried.read(point, as: LiftedLine.self) }
    }

    /// A place is asked whether it takes something by its content type.
    @available(macOS 15.2, *)
    @Test func aLineAndAPointAreOfTypesOfTheirOwnThatTheAppDeclares() throws {
        let (line, point) = (LiftedLine.importedContentTypes(), LiftedPoint.importedContentTypes())
        #expect(line.count == 1 && point.count == 1)
        #expect(!line[0].conforms(to: point[0]) && !point[0].conforms(to: line[0]))
        let info = try CommittedFile.bytes("App/Info.plist")
        for type in line + point { #expect(info.contains(Array("<string>\(type.identifier)</string>".utf8))) }
    }
}
