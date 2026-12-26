import EngineInterface
import SwiftUI
import TestSupport
import Testing

@testable import AppUI
@testable import Worksheet

/// The edited line, the last of a worksheet that is opened, is in view whichever
/// line is answered first, as a line above it grows with its answer on a row of its
/// own. Against the scripted engine, which holds its replies until the test says.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct EditedRowInViewTests {
    /// As wide as a phone opened on its side, and as a closed one, and low enough
    /// that not all the lines have room.
    nonisolated private static let widths = [951.0, 390]
    /// The first line answered last, and the last answered first.
    nonisolated private static let orders = [[0, 1, 2, 3, 4], [4, 0, 1, 2, 3], [4, 3, 2, 1, 0]]
    /// The space beneath the last line, and the rule there.
    private static let beneath = 17.0

    @Test(arguments: widths, orders)
    func theEditedLineStaysInViewAsLinesAboveItGrow(width: Double, order: [Int]) async throws {
        let typed = Session(engine: ScriptedEngine(state: .loading))
        let long = Array(repeating: ["minus", "y", "minus", "x"], count: 12).flatMap(\.self)
        for (index, keys) in [["minus", "3"], long, long, long, ["minus", "3"]].enumerated() {
            if index > 0 { typed.execute() }
            for name in ["\(index + 1)"] + keys { typed.press(try LineTests.key(name)) }
        }
        let requests = typed.history.present.asking.map(\.request)
        try #require(requests.count == 5)
        var script: [EngineRequest: ScriptedEngine.Reply] = [:]
        for (index, request) in requests.enumerated() {
            // The answer of a long line is another long one, so it is beneath it.
            let answer = requests[[4, 2, 3, 1, 0][index]].expression
            script[request] = .held(.result(EngineResult(EngineResult.Form(answer), check: .unchecked)))
        }
        let engine = ScriptedEngine(state: .ready, script: script)
        let session = Session(
            Opening(typed.history.present), engine: engine, clock: TestClock(), saving: UnsavedWorksheet())
        let host = NSHostingView(rootView: WorksheetView(session: session))
        host.frame = CGRect(x: 0, y: 0, width: width, height: 480)
        let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        let opened = try await Self.settled(host)
        var tallest = opened.height
        for index in order {
            await engine.release(requests[index])
            let list = try await Self.settled(host)
            #expect(list.unseen <= Self.beneath, "\(list.unseen) points are out of view as line \(index) is answered")
            tallest = max(tallest, list.height)
        }
        #expect(tallest > opened.height + 20, "No line grew")
    }

    /// How tall what the list scrolls is, and how much of it is beneath the list's
    /// foot, once neither changes.
    private static func settled(_ host: NSView) async throws -> Lines {
        var (before, now): (Lines?, Lines?)
        repeat {
            for _ in 0..<8 {
                host.layoutSubtreeIfNeeded()
                try await Task.sleep(for: .milliseconds(20))
            }
            let list = try #require(scrolls(host).max { $0.frame.height < $1.frame.height })
            let height = try #require(list.documentView).frame.height
            (before, now) = (now, Lines(height: height, unseen: height - list.contentView.bounds.maxY))
        } while before != now
        return try #require(now)
    }

    private struct Lines: Equatable {
        let height: Double
        let unseen: Double
    }

    private static func scrolls(_ view: NSView) -> [NSScrollView] {
        ((view as? NSScrollView).map { [$0] } ?? []) + view.subviews.flatMap(scrolls)
    }
}
