import SwiftUI
import Testing

@testable import AppUI

/// A line an operation made shows the operation's name above what it holds,
/// which is what VoiceOver reads for it, and a line typed shows none.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct OperationCaptionTests {
    @Test func aLineABadgeMadeSaysItsOperationAndALineTypedSaysNone() async throws {
        let session = try SessionTests.typed(SessionTests.squareLessOne)
        try SessionTests.selectAll(session)
        for badge in ["Factor", "Differentiate by x"] {
            session.run(try #require(session.offers.first { $0.badge == badge }))
        }
        await session.settle()
        #expect(
            session.lines.map { $0.origin.flatMap(OperationCaption.name) } == [nil, "Factor", "Differentiate by x"])
        let renderer = ImageRenderer(content: WorksheetView(session: session).frame(width: 390, height: 844))
        #expect(renderer.cgImage != nil)
    }
}
