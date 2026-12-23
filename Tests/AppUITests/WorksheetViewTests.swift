import SwiftUI
import TestSupport
import Testing

@testable import AppUI

/// The worksheet's screen, in a view that makes its session as it draws it.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct WorksheetViewTests {
    /// The sessions made for a screen, in order.
    @MainActor private final class Made {
        var sessions: [Session] = []
    }

    /// A view around the worksheet, as the app's window is, whose body makes
    /// a session each time it runs.
    private struct Around: View {
        let made: Made

        var body: some View {
            let session = Session(engine: ScriptedEngine())
            made.sessions.append(session)
            return WorksheetView(session: session)
        }
    }

    /// Draws what waits to be drawn.
    private static func draw(_ host: NSHostingView<Around>) async throws {
        for _ in 0..<5 {
            host.layoutSubtreeIfNeeded()
            try await Task.sleep(for: .milliseconds(20))
        }
    }

    @Test func whatChangesInTheWorksheetDoesNotDrawWhatIsAroundItAgain() async throws {
        let made = Made()
        let host = NSHostingView(rootView: Around(made: made))
        host.frame = CGRect(x: 0, y: 0, width: 390, height: 844)
        let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        try await Self.draw(host)
        let session = try #require(made.sessions.first)
        for key in ["1", "plus", "2"] {
            session.press(try LineTests.key(key))
            try await Self.draw(host)
        }
        session.execute()
        session.undo()
        await session.settle()
        try await Self.draw(host)
        #expect(session.history.stepsMade > 0)
        #expect(made.sessions.count == 1, "\(made.sessions.count) sessions made for one screen")
    }
}
