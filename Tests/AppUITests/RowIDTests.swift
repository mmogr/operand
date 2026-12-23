import ExpressionCore
import SwiftUI
import Testing

@testable import AppUI
@testable import Worksheet

/// A line that a divider moves to a new section is drawn as it is typed
/// there: after each key the screen is what a view made then draws.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct RowIDTests {
    private static let divider = Array(repeating: "more templates", count: 3) + ["section divider"]

    /// `session`'s worksheet in a window that stays, as the app's does.
    @MainActor private struct Screen {
        let host: NSHostingView<WorksheetView>
        let window: NSWindow

        init(_ session: Session) {
            host = NSHostingView(rootView: WorksheetView(session: session))
            host.frame = CGRect(x: 0, y: 0, width: 390, height: 844)
            window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.contentView = host
        }

        func picture() async throws -> Data {
            for _ in 0..<5 {
                host.layoutSubtreeIfNeeded()
                try await Task.sleep(for: .milliseconds(20))
            }
            let bitmap = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
            host.cacheDisplay(in: host.bounds, to: bitmap)
            return try #require(bitmap.tiffRepresentation)
        }
    }

    /// Does each of `steps` to `session` with its worksheet on a screen, and
    /// expects the screen to come to what a new view of it draws, which the
    /// last step changed.
    private func expectDrawn(_ session: Session, _ what: String, after steps: [() throws -> Void]) async throws {
        let screen = Screen(session)
        _ = try await screen.picture()
        var before = Data()
        for (index, step) in steps.enumerated() {
            if index == steps.count - 1 { before = try await Screen(session).picture() }
            try step()
            await session.settle()
            _ = try await screen.picture()
        }
        let new = Screen(session)
        var (drawn, expected) = (try await screen.picture(), try await new.picture())
        // A busy machine may take longer to draw; the wait ends in seconds.
        for _ in 0..<20 where drawn != expected {
            (drawn, expected) = (try await screen.picture(), try await new.picture())
        }
        #expect(drawn == expected, "\(what): not what a new view draws")
        #expect(before != expected, "\(what): the last step draws nothing")
    }

    private func press(_ names: [String], in session: Session) -> () throws -> Void {
        { _ = try WorksheetSessionTests.pressing(names, in: session) }
    }

    @Test func aLineADividerMovesIsDrawnAsItIsTyped() async throws {
        let typed = ["x", "plus", "1"]
        for (what, before, divider) in [
            ("on a new line", ["2", "minus", "x", "execute"], Self.divider),
            ("on a line typed", ["2", "execute", "3"], Self.divider), ("on the first line", [], Self.divider),
            ("twice", ["2", "execute"], Self.divider + ["section divider"]),
        ] {
            let session = try WorksheetSessionTests.pressing(before)
            try await expectDrawn(
                session, "a divider \(what)",
                after: [press(divider, in: session)] + typed.map { press([$0], in: session) })
        }
    }

    @Test func aLineBelowTheOneDividedAtIsDrawnAsItIsTyped() async throws {
        let session = try WorksheetSessionTests.pressing(["2", "execute", "3", "execute", "4"])
        session.tap(session.lines[1].id, at: Cursor(slot: .root, offset: 1))
        try await expectDrawn(
            session, "the line below",
            after: [
                press(Self.divider, in: session),
                { session.tap(session.lines[2].id, at: Cursor(slot: .root, offset: 1)) },
                press(["plus"], in: session), press(["1"], in: session),
            ])
    }

    @Test func aLineIsDrawnAsItIsTypedAfterADividerIsUndoneAndRedone() async throws {
        for steps in [1, 2] {
            let session = try WorksheetSessionTests.pressing(["2", "execute"])
            let back: [() throws -> Void] = [{ session.undo() }, { session.redo() }]
            try await expectDrawn(
                session, "\(steps) steps",
                after: [press(Self.divider, in: session)] + back.prefix(steps)
                    + [press(["x"], in: session), press(["plus"], in: session)])
        }
    }

    @Test func aRowIsKnownByItsLineAndTheSectionItIsIn() throws {
        let session = try SectionsSessionTests.divided()
        let worksheet = session.history.present
        let rows = session.lines.map { RowID(of: $0.id, in: worksheet) }
        #expect(rows.map { $0?.section } == worksheet.sections.map(\.id))
        #expect(rows.map { $0?.line } == session.lines.map(\.id))
        #expect(rows[0] == RowID(section: worksheet.sections[0].id, line: session.lines[0].id))
        #expect(RowID(of: LineID(9_999), in: worksheet) == nil)
    }
}
