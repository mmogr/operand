import Editor
import SwiftUI
import Testing

@testable import AppUI

/// The outline of a selection in a line, which is drawn outside the maths.
@MainActor
struct SelectionOutlineTests {
    private static let size = CGSize(width: 200, height: 60)
    private static let (pointSize, margin) = (24.0, 10.0)

    /// Where the pixels `isIn` takes are in what the line of `session` draws, set in
    /// from the corner by the margin, in points.
    private func places(of session: Session, _ isIn: (NSColor) -> Bool) async throws -> CGRect {
        let line = LineExpression(
            session: session, line: session.lines[0], was: nil, showsCaret: false, pointSize: Self.pointSize,
            touched: {})
        let view = line.padding(Self.margin).foregroundStyle(.white)
            .frame(width: Self.size.width, height: Self.size.height, alignment: .topLeading).background(.black)
        let host = NSHostingView(rootView: view)
        host.frame = CGRect(origin: .zero, size: Self.size)
        let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        for _ in 0..<5 {
            host.layoutSubtreeIfNeeded()
            try await Task.sleep(for: .milliseconds(20))
        }
        let bitmap = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: bitmap)
        let scale = Double(bitmap.pixelsWide) / Self.size.width
        var found = CGRect.null
        for row in 0..<bitmap.pixelsHigh {
            for column in 0..<bitmap.pixelsWide {
                guard let ink = bitmap.colorAt(x: column, y: row)?.usingColorSpace(.sRGB), isIn(ink) else { continue }
                found = found.union(CGRect(x: column, y: row, width: 1, height: 1))
            }
        }
        return CGRect(
            x: found.minX / scale, y: found.minY / scale, width: found.width / scale, height: found.height / scale)
    }

    @Test func aSelectionsOutlineIsWholeAndTheMathsStaysWhereItWas() async throws {
        let session = try SessionTests.typed(["7", "minus", "x"])
        let isMaths = { (ink: NSColor) in ink.blueComponent > 0.9 }
        let before = try await places(of: session, isMaths)
        #expect(!before.isNull && before.minX >= Self.margin)
        session.selectLine()
        #expect(try await places(of: session, isMaths) == before, "The maths moved as it was selected")
        // The stroke, and not the lighter amber inside it.
        let outline = try await places(of: session) { $0.redComponent > 0.7 && $0.blueComponent < 0.5 }
        let expression = ImageRenderer(content: ExpressionView(session.lines[0].expression, pointSize: Self.pointSize))
        let maths = try #require(expression.cgImage)
        let outset = ExpressionView.outset(fontSize: Self.pointSize)
        #expect(abs(outline.minX - (Self.margin - outset)) <= 1 && abs(outline.minY - (Self.margin - outset)) <= 1)
        #expect(abs(outline.maxX - (Self.margin + Double(maths.width) + outset)) <= 1)
        #expect(abs(outline.maxY - (Self.margin + Double(maths.height) + outset)) <= 1)
    }
}
