import EngineInterface
import ExpressionCore
import SwiftUI
import TestSupport
import Testing

@testable import AppUI
@testable import Worksheet

/// What VoiceOver has in place of what is seen and touched. Heard in a simulator,
/// not here.
@MainActor
struct VoiceOverTests {
    /// `(1 + 2)/x`, typed key by key.
    private func fraction() throws -> AppUI::Line {
        try LineTests.typed(["fraction", "1", "plus", "2", "next slot", "x"])
    }

    @Test func voiceOverMovesTheCursorAPlaceAtATimeToEachEndAndSelectsThere() throws {
        var line = try fraction()
        #expect(line.spokenPlace == "in the denominator, after x")
        var heard: [String] = []
        line.moveCaret(by: -99)
        for _ in line.tree.places {
            heard.append(line.spokenPlace)
            line.moveCaret(by: 1)
        }
        #expect(line.cursor == line.tree.places.last, "It is not at the end after as many steps as there are places")
        #expect(Set(heard).count == heard.count, "Two places are read alike: \(heard)")
        line.moveCaret(by: 1)
        #expect(line.cursor == line.tree.places.last)
        line.moveCaret(by: -2)
        line.selectBesideCaret()
        #expect(line.spokenPlace == "x, selected")
        line.selectLine()
        #expect(line.spokenPlace == line.tree.spokenForm() + ", selected")
        let place = line.cursor
        line.moveCaret(by: 0)
        #expect(line.selection == nil && line.path.isEmpty && line.cursor == place)
    }

    @Test func whatIsSaidOfALineIsWhatIsAtItsRight() async throws {
        let engine = ScriptedEngine(script: [
            try WorkingSessionTests.request(): .result(try WorkingSessionTests.result())
        ])
        let session = try SessionTests.typed(["x", "plus"], over: engine)
        #expect(session.said(of: session.lines[0]) == "This operator has nothing on one side of it.")
        session.press(try LineTests.key("1"))
        #expect(session.said(of: session.lines[0]) == nil, "A line that waits says something")
        await session.settle()
        #expect(session.said(of: session.lines[0]) == "1 plus x")
        session.execute()
        #expect(session.said(of: session.lines[1]) == nil, "An empty line says something")
        session.press(try LineTests.key("5"))
        #expect(session.said(of: session.lines[1]) == SameMark.words)
    }

    /// VoiceOver's swipe up on a slider, as the element's own action. SwiftUI calls
    /// it from inside its own pass, where the list is not told where its rows are.
    /// The slider's line shows its answer as the adjustment ends, a row of another
    /// height where that is 3/2 after 1, and lines scrolled by hand could not be
    /// kept in their places there (`LinesInPlace`).
    @Test func voiceOversAdjustmentOfASliderIsTakenInOnceItsActionIsOver() async throws {
        let session = Session(engine: PlottingSessionTests.engine())
        try PlottingSessionTests.press(["a", "times", "x"], on: session)
        try PlottingSessionTests.plot(session)
        await session.settle()
        let screen = WaitingRowsTests.Screen(session, showsGraph: true)
        _ = try await screen.places(of: 2)
        let sliders = screen.elements("a")
        #expect(sliders.count == 1 && session.sliders.map(\.value.text) == ["1"])
        let slider = try #require(sliders.first)
        var (isAsked, restedWhileAsked): (Bool, [Bool]) = (false, [])
        session.takingIn = { change in
            let wasMoving = session.held.moving != nil
            change()
            if wasMoving, session.held.moving == nil { restedWhileAsked.append(isAsked) }
        }
        isAsked = true
        #expect(slider.accessibilityPerformIncrement?() == true)
        isAsked = false
        await WorkingSessionTests.until { session.sliders.map(\.value.text) == ["2"] }
        #expect(restedWhileAsked == [false], "The slider's line showed its answer inside the action")
    }

    /// What VoiceOver was told, in order.
    private final class Told {
        var words: [AttributedString] = []
    }

    /// A save fails, which the store says, fails again for another reason, and
    /// then succeeds. The sentence is drawn in a window, as SwiftUI follows what
    /// the session says only there, and is given what to tell VoiceOver with, so
    /// nothing is posted to the system and nothing is heard.
    @Test func voiceOverIsToldOfAFailedSaveAsItIsSaidAndOfAnotherThatTakesItsPlace() async throws {
        let store = MemoryStore()
        let session = Session(.started, engine: ScriptedEngine(), saving: store)
        let told = Told()
        let host = NSHostingView(
            rootView: SavingNotice(session: session, pointSize: 27) { told.words.append($0) }.frame(width: 382))
        let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        /// Returns once the sentence drawn is `sentence` and VoiceOver was told `count` times.
        func drawn(_ sentence: String?, told count: Int) async throws {
            while session.savingSentence != sentence || told.words.count < count {
                host.layoutSubtreeIfNeeded()
                try await Task.sleep(for: .milliseconds(5))
            }
            host.layoutSubtreeIfNeeded()
        }
        try await drawn(nil, told: 0)
        #expect(told.words.isEmpty, "VoiceOver was told of a save that did not fail")
        await store.say("Not saved.")
        try await drawn("Not saved.", told: 1)
        await store.say("Too long to save.")
        try await drawn("Too long to save.", told: 2)
        await store.say(nil)
        try await drawn(nil, told: 2)
        #expect(told.words.map { String($0.characters) } == ["Not saved.", "Too long to save."])
        #expect(told.words.allSatisfy { $0.accessibilitySpeechAnnouncementPriority == .high })
        #expect(told.words == ["Not saved.", "Too long to save."].map(SavingNotice.announcement))
    }
}
