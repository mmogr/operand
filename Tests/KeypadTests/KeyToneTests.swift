import SwiftUI
import Testing

@testable import Keypad

/// Each key has the tone of what it does, and what is written on it can be
/// read.
struct KeyToneTests {
    private static func names(_ tone: KeyTone) -> Set<String> {
        Set(KeyTable.keys.filter { KeyTone($0.action) == tone }.map(\.name))
    }

    @Test func eachKeyHasTheToneOfWhatItDoes() {
        #expect(Self.names(.digit) == Set((0...9).map(String.init) + ["point"]))
        #expect(
            Self.names(.turning) == [
                "backspace", "next slot", "more templates", "digits", "letters", "functions", "shift",
            ])
        #expect(Self.names(.execute) == ["execute"])
        #expect(
            Self.names(.typing).isSuperset(of: ["plus", "x", "pi", "sine", "fraction", "answer", "close brackets"]))
    }

    /// The contrast of two colours as WCAG has it, from 1 to 21.
    private static func contrast(_ one: Color, _ other: Color) -> Double {
        let light = [one, other].map { color in
            let parts = color.resolve(in: EnvironmentValues())
            return 0.2126 * Double(parts.linearRed) + 0.7152 * Double(parts.linearGreen)
                + 0.0722 * Double(parts.linearBlue)
        }.sorted()
        return (light[1] + 0.05) / (light[0] + 0.05)
    }

    @Test func whatIsWrittenOnAKeyCanBeRead() {
        #expect(abs(Self.contrast(.white, .black) - 21) < 0.01)
        for tone in KeyTone.allCases { #expect(Self.contrast(tone.ink, tone.ground) >= 4.5, "\(tone)") }
    }

    @Test func eachToneIsLighterThanTheNextAndAllThanTheGround() {
        let tones = [KeyTone.digit, .typing, .turning].map(\.ground) + [KeypadView.graphite]
        for (one, next) in zip(tones, tones.dropFirst()) {
            #expect(Self.contrast(.black, one) > Self.contrast(.black, next))
        }
    }
}
