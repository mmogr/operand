import ExpressionCore
import SwiftUI
import Testing

@testable import AppUI

/// The context row draws the reason nothing is offered on a selection.
@MainActor
struct ContextRowTests {
    /// The row over `keys`, all of what they type selected.
    private func picture(of keys: [String]) throws -> Data {
        let session = try SessionTests.typed(keys)
        try SessionTests.selectAll(session)
        #expect(session.offers.isEmpty && !session.offersPlot)
        #expect(session.editor.path.map(\.name) == ["number", "line"])
        let row = ContextRow(session: session, plot: {}, showExample: { _ in })
        let host = NSHostingView(rootView: row.frame(width: 600, height: 44))
        host.frame = CGRect(x: 0, y: 0, width: 600, height: 44)
        let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        let bitmap = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: bitmap)
        return try #require(bitmap.tiffRepresentation)
    }

    /// An equation of numbers is offered nothing either, and has no sentence:
    /// its row is the path's chips alone.
    @Test func anInequalitySelectedWholeHasItsSentenceDrawn() throws {
        let equation = try picture(of: ["1", "equals", "2"])
        #expect(try equation == picture(of: ["3", "equals", "4"]))
        #expect(try equation != picture(of: ["1", "is less than", "2"]))
    }
}
