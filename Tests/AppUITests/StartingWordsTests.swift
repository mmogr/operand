import ExpressionCore
import SwiftUI
import TestSupport
import Testing

@testable import AppUI
@testable import Worksheet

/// What a worksheet with nothing in it says, in a window, as VoiceOver finds it.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct StartingWordsTests {
    private static func isSaid(_ screen: WaitingRowsTests.Screen) -> Bool {
        let (words, help) = (screen.texts(Said.whatToType), screen.elements(HelpScreen.title))
        #expect(words.count == help.count && words.count < 2)
        return !words.isEmpty
    }

    /// Where the lines are once the words are there, or are gone, and nothing moves.
    /// The number of lines may be as it was, so it alone does not say the screen is drawn.
    private static func places(of count: Int, in screen: WaitingRowsTests.Screen, said: Bool) async throws -> [CGRect] {
        var places = try await screen.places(of: count)
        while isSaid(screen) != said { places = try await screen.places(of: count) }
        return places
    }

    @Test func anEmptyWorksheetSaysWhatCanBeTypedAndTheFirstKeyTakesThatAwayAndMovesNoLine() async throws {
        let session = Session(engine: ScriptedEngine())
        let screen = WaitingRowsTests.Screen(session)
        let empty = try await Self.places(of: 1, in: screen, said: true)
        session.press(try LineTests.key("2"))
        let typed = try await Self.places(of: 1, in: screen, said: false)
        // A screen rounds the line's height to a pixel, which is a whole point on some.
        let pixel = 1 / screen.window.backingScaleFactor + 0.001
        #expect(abs(typed[0].minY - empty[0].minY) < pixel && abs(typed[0].maxY - empty[0].maxY) < pixel)
        session.press(try LineTests.key("backspace"))
        #expect(try await Self.places(of: 1, in: screen, said: true) == empty)
        for name in ["2", "execute", "3"] { session.press(try LineTests.key(name)) }
        _ = try await Self.places(of: 2, in: screen, said: false)
        session.clear()
        #expect(try await Self.places(of: 1, in: screen, said: true) == empty)
        session.undo()
        _ = try await Self.places(of: 2, in: screen, said: false)
        session.redo()
        #expect(try await Self.places(of: 1, in: screen, said: true) == empty)
    }

    /// A line that is empty with another beside it, or under a title, is no empty
    /// worksheet, and with no keypad shown nothing can be typed.
    @Test func itIsSaidOnlyWithNothingElseInTheWorksheetAndTheKeypadThere() throws {
        for (keys, isSaid) in [([], true), (["2", "execute"], false), (["section divider"], false)] {
            let worksheet = try SessionTests.typed(keys, over: ScriptedEngine()).history.present
            #expect(StartingWords.areSaid(of: worksheet, in: .linesOverKeypad) == isSaid, "\(keys)")
            #expect(StartingWords.areSaid(of: worksheet, in: .besideGraph) == isSaid, "\(keys)")
            #expect(!StartingWords.areSaid(of: worksheet, in: .linesOverGraph))
        }
    }

    @Test func voiceOverReadsItAfterTheLineAndHelpIsAButtonAfterIt() async throws {
        let screen = WaitingRowsTests.Screen(Session(engine: ScriptedEngine()))
        let line = try #require(try await screen.places(of: 1).first)
        let words = try #require(screen.texts(Said.whatToType).first?.accessibilityFrame?())
        let help = try #require(screen.elements(HelpScreen.title).first)
        let place = try #require(help.accessibilityFrame?())
        // On the screen, up is more.
        #expect(words.minY > line.maxY && words.maxX < place.minX && place.maxX <= screen.window.frame.maxX - 16)
        #expect(place.width >= 44 && place.height >= 44)
        #expect(help.accessibilityRole?() == .button)
        let read = screen.read.filter { ["Expression", Said.whatToType, HelpScreen.title].contains($0) }
        #expect(read == ["Expression", Said.whatToType, HelpScreen.title])
    }
}
