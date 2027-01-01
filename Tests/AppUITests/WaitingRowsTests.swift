import EngineInterface
import SwiftUI
import TestSupport
import Testing

@testable import AppUI
@testable import Worksheet

/// A worksheet opened while the engine loads: its lines are where they are once
/// they are answered from the first frame on, whatever each waits for, where the
/// answer only says its line again. Against the scripted engine, which is not told
/// that it has loaded, and holds its replies, until the test says.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct WaitingRowsTests {
    /// The worksheet in a window as wide as a closed phone, or `width` points, read as VoiceOver
    /// reads it, with the graph and its sliders if `showsGraph`.
    @MainActor struct Screen {
        let host: NSHostingView<WorksheetView>
        let window: NSWindow

        init(_ session: Session, showsGraph: Bool = false, width: Double = 390) {
            host = NSHostingView(rootView: WorksheetView(session: session, showsGraph: showsGraph))
            host.frame = CGRect(x: 0, y: 0, width: width, height: 844)
            window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.contentView = host
            // SwiftUI makes the elements only once something reads the screen, as
            // this says to it. The Swift name of the method is deprecated.
            NSApplication.shared.perform(
                NSSelectorFromString("accessibilitySetValue:forAttribute:"), with: true, with: "AXEnhancedUserInterface"
            )
        }

        /// Where each line's expression is, top to bottom, once what is drawn has
        /// settled on `count` of them.
        func places(of count: Int) async throws -> [CGRect] {
            var (before, now): ([CGRect], [CGRect]) = ([], [])
            repeat {
                for _ in 0..<5 {
                    host.layoutSubtreeIfNeeded()
                    try await Task.sleep(for: .milliseconds(20))
                }
                (before, now) = (now, elements("Expression").compactMap { $0.accessibilityFrame?() })
            } while now.count != count || now != before
            return now.sorted { $0.maxY > $1.maxY }
        }

        /// The elements VoiceOver calls `name`.
        func elements(_ name: String) -> [AnyObject] { Self.all(in: host).filter { $0.accessibilityLabel?() == name } }

        /// The texts that say `words`, which a Mac has as their value.
        func texts(_ words: String) -> [AnyObject] { Self.all(in: host).filter { Self.value($0) == words } }

        /// What each element is called, or what a text says, in the order VoiceOver
        /// comes to them.
        var read: [String] {
            Self.all(in: host).compactMap { element in
                element.accessibilityLabel?().flatMap { $0.isEmpty ? nil : $0 } ?? Self.value(element)
            }
        }

        private static func value(_ element: AnyObject) -> String? {
            let value = NSSelectorFromString("accessibilityValue")
            return element.responds(to: value) ? element.perform(value)?.takeUnretainedValue() as? String : nil
        }

        private static func all(in element: AnyObject) -> [AnyObject] {
            [element] + (element.accessibilityChildren?() ?? []).flatMap { all(in: $0 as AnyObject) }
        }
    }

    /// `lines` as saved, opened over an engine that gives each back as it is.
    @MainActor private struct Opened {
        let session: Session
        let engine: ScriptedEngine
        let clock = TestClock()
        /// What each line asks, in order.
        let requests: [EngineRequest]

        init(_ lines: [[String]]) throws {
            let typed = Session(engine: ScriptedEngine(state: .loading))
            for keys in lines {
                if typed.lines[0].expression != .empty { typed.execute() }
                for name in keys { typed.press(try LineTests.key(name)) }
            }
            requests = typed.history.present.asking.map(\.request)
            var script: [EngineRequest: ScriptedEngine.Reply] = [:]
            for request in requests {
                let result = EngineResult(EngineResult.Form(request.expression), check: .unchecked)
                script[request] = .held(.result(result))
            }
            engine = ScriptedEngine(state: .loading, script: script)
            session = Session(Opening(typed.history.present), engine: engine, clock: clock, saving: UnsavedWorksheet())
        }
    }

    /// The first three with the check mark beside them, the last with no room for
    /// it, so it is on a row beneath.
    private static let short = ["1", "minus", "x"]
    private static let lines =
        [short, short + ["minus", "2"], short + ["minus", "1", "2", "minus", "x", "minus", "y"]]
        + [["3"] + Array(repeating: ["minus", "y", "minus", "x"], count: 5).flatMap(\.self)]

    @Test func noLineMovesFromTheFirstFrameUntilEachIsAnsweredWithTheMarkThatItIsTheSame() async throws {
        let opened = try Opened(Self.lines)
        let (session, engine) = (opened.session, opened.engine)
        #expect(opened.requests.count == 4)
        let screen = Screen(session)
        let first = try await screen.places(of: 4)
        #expect(session.lines.allSatisfy { session.progress(of: $0) == nil })
        // Of each line and of the load.
        await opened.clock.waitUntilBegun(5)
        await opened.clock.move(by: LineProgress.delay)
        await WorkingSessionTests.until { session.lines.allSatisfy { session.progress(of: $0) == .loading } }
        #expect(try await screen.places(of: 4) == first, "The lines moved as they showed that they wait")
        #expect(screen.elements(LineProgress.loading.sentence).count == 4)
        await engine.load(.ready)
        await WorkingSessionTests.until { session.lines.allSatisfy { session.progress(of: $0) == .working } }
        #expect(try await screen.places(of: 4) == first, "The lines moved as the engine had loaded")
        #expect(screen.elements(LineProgress.working.sentence).count == 4)
        for request in opened.requests {
            await engine.release(request)
            #expect(try await screen.places(of: 4) == first, "The lines moved as an answer came")
        }
        await session.settle()
        #expect(session.lines.allSatisfy { $0.answerRepeatsTheLine })
        #expect(try await screen.places(of: 4) == first)
    }

    /// As VoiceOver's double tap does. The rest is a touch's, in `make test-ui`.
    @Test func theMarkOfALineCancelsIt() async throws {
        let opened = try Opened([Self.short, ["2", "minus", "x"]])
        let session = opened.session
        let screen = Screen(session)
        _ = try await screen.places(of: 2)
        await opened.clock.waitUntilBegun(3)
        await opened.clock.move(by: LineProgress.delay)
        await WorkingSessionTests.until { session.progress(of: session.lines[1]) == .loading }
        _ = try await screen.places(of: 2)
        let marks = screen.elements(LineProgress.loading.sentence)
            .sorted { ($0.accessibilityFrame?().minY ?? 0) > ($1.accessibilityFrame?().minY ?? 0) }
        #expect(marks.count == 2)
        #expect(marks.first?.accessibilityPerformPress?() == true)
        #expect(session.lines.map(\.state) == [.stopped(opened.requests[0]), .waiting(opened.requests[1])])
    }
}
