import SwiftUI
import Testing

@testable import AppUI
@testable import Worksheet

/// The edited line is in a card with its answer in amber, and the others have
/// a thin rule between them.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct LineGroundTests {
    @Test func aRuleIsBetweenLinesOfASectionAndNotAtTheCard() {
        func ruled(_ lines: ClosedRange<Int>, editing: Int) -> [Int] {
            LineGround.ruled(lines.map(LineID.init), editing: LineID(editing)).map(\.value).sorted()
        }
        // The first of a section has none, whatever is edited.
        #expect(ruled(1...4, editing: 9) == [2, 3, 4])
        #expect(ruled(1...4, editing: 1) == [3, 4])
        #expect(ruled(1...4, editing: 2) == [4])
        #expect(ruled(1...4, editing: 4) == [2, 3])
        #expect(ruled(1...1, editing: 1).isEmpty && ruled(1...1, editing: 9).isEmpty)
        #expect(LineGround.ruled([], editing: LineID(1)).isEmpty)
    }

    /// The row's size, and the place of what is in it, are the same in the
    /// card, under a rule and with neither, at each text size.
    @Test(arguments: [22.0, 27, 80])
    func nothingInARowMovesAsItIsEdited(pointSize: Double) throws {
        func places(isEdited: Bool, isRuled: Bool) throws -> [CGRect] {
            var content = CGRect.zero
            let row = Color.red.frame(maxWidth: .infinity).frame(height: 30)
                .onGeometryChange(for: CGRect.self) {
                    $0.frame(in: .named("row"))
                } action: {
                    content = $0
                }
                .modifier(LineGround(isEdited: isEdited, isRuled: isRuled, pointSize: pointSize))
                .coordinateSpace(.named("row"))
            let image = try #require(ImageRenderer(content: row.frame(width: 300)).cgImage)
            return [content, CGRect(x: 0, y: 0, width: image.width, height: image.height)]
        }
        let plain = try places(isEdited: false, isRuled: false)
        #expect(plain[0].width > 0 && plain[1].height > plain[0].height)
        #expect(try places(isEdited: true, isRuled: false) == plain)
        #expect(try places(isEdited: false, isRuled: true) == plain)
    }

    /// Whether amber, and whether white, is in what `view` draws.
    static func inks<Drawn: View>(of view: Drawn) async throws -> [Bool] {
        let ground = view.foregroundStyle(.white).frame(width: 360, height: 80).background(.black)
        let host = NSHostingView(rootView: ground)
        host.frame = CGRect(x: 0, y: 0, width: 360, height: 80)
        let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        for _ in 0..<5 {
            host.layoutSubtreeIfNeeded()
            try await Task.sleep(for: .milliseconds(20))
        }
        let bitmap = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: bitmap)
        var (amber, white) = (false, false)
        for row in 0..<bitmap.pixelsHigh {
            for column in 0..<bitmap.pixelsWide {
                guard let ink = bitmap.colorAt(x: column, y: row)?.usingColorSpace(.sRGB) else { continue }
                amber = amber || ink.redComponent > ink.blueComponent + 0.4
                white = white || ink.blueComponent > 0.9
            }
        }
        return [amber, white]
    }

    @Test func onlyTheEditedLinesAnswerIsAmber() async throws {
        let session = Session(engine: PlottingSessionTests.engine())
        try PlottingSessionTests.press(
            ["a", "defined as", "1", "execute", "9", "minus", "a", "execute", "8", "minus", "a"], on: session)
        await session.settle()
        func answer(_ index: Int) -> LineAnswer {
            LineAnswer(session: session, line: session.lines[index], held: nil, pointSize: 27)
        }
        #expect(session.editing == session.lines[2].id)
        #expect(try await Self.inks(of: answer(2)) == [true, false])
        #expect(try await Self.inks(of: answer(1)) == [false, true])
        // A sentence in place of the answer keeps its grey.
        try PlottingSessionTests.press(["minus"], on: session)
        await session.settle()
        #expect(session.lines[2].state.sentence != nil)
        #expect(try await Self.inks(of: answer(2))[0] == false)
    }
}
