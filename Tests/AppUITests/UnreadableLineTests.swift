import ExpressionCore
import MathLayout
import SwiftUI
import TestSupport
import Testing

@testable import AppUI
@testable import Editor
@testable import Worksheet

/// A line that does not read says what is wrong and marks where: `(×)² − 1`,
/// a times typed for an x, says an operator has nothing beside it, and its
/// `×` is underlined.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct UnreadableLineTests {
    @Test func aTimesTypedForAnXSaysWhatIsWrongAndIsMarked() async throws {
        let session = try SessionTests.typed([
            "brackets", "times", "close brackets", "power", "2", "next slot", "minus", "1",
        ])
        await session.settle()
        let line = session.lines[0]
        #expect(line.state.sentence == "This operator has nothing on one side of it.")
        let mark = try #require(line.state.unreadablePart)
        let marked = try #require(line.expression.slot(mark.slot)?.nodes[mark.range])
        #expect(marked.map(\.kind) == [.times])
        let font = try #require(MathFont.stixTwo)
        let layout = MathLayout.Layout(line.expression, metrics: font.metrics)
        #expect(ExpressionView.underline(mark, in: line.expression, layout: layout, fontSize: 24) != nil)
        let renderer = ImageRenderer(content: WorksheetView(session: session).frame(width: 390, height: 844))
        #expect(renderer.cgImage != nil)
    }
}
