import SwiftUI
import Testing

@testable import AppUI
@testable import Graph
@testable import Keypad

/// What the app draws can be read on what it is drawn on: words at 4.5 to one,
/// and marks that mean something at three to one. With Increase Contrast none
/// is weaker, and what is quiet is stronger. What is written on a key is held
/// by `KeyToneTests`.
@MainActor struct ContrastTests {
    /// A colour's parts as they are in sRGB, in which one is laid over another.
    private struct Ink {
        var parts: [Double]
        let opacity: Double

        init(_ color: Color) {
            let resolved = color.resolve(in: EnvironmentValues())
            parts = [resolved.red, resolved.green, resolved.blue].map(Double.init)
            opacity = Double(resolved.opacity)
        }

        func over(_ ground: Ink) -> Ink {
            var laid = Ink(.black)
            laid.parts = zip(parts, ground.parts).map { $0 * opacity + $1 * (1 - opacity) }
            return laid
        }

        var light: Double {
            let linear = parts.map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
            return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
        }
    }

    /// The contrast of `color` laid on `ground` with it, as WCAG has it.
    private static func contrast(_ color: Color, on ground: Ink) -> Double {
        let light = [Ink(color).over(ground).light, ground.light].sorted()
        return (light[1] + 0.05) / (light[0] + 0.05)
    }

    private static let ground = Ink(KeypadView.graphite)
    private static let card = Ink(LineGround.lighter).over(ground)
    private static let bubble = Ink(BubbleGlass.ground)
    private static let curves = (0..<6).map { CurveStyle(slot: $0).color }

    @Test func aContrastIsWhatItIsKnownToBe() {
        #expect(abs(Self.contrast(.white, on: Ink(.black)) - 21) < 0.01)
        #expect(abs(Self.contrast(.white.opacity(0.5), on: Ink(.black)) - 5.28) < 0.01)
        #expect(Self.contrast(.white.opacity(0), on: Ink(.black)) == 1)
    }

    @Test(arguments: [false, true])
    func wordsCanBeRead(isStrong: Bool) {
        let answer = KeypadView.amber
        let dimmed = AnswerView.dimmed(isStrong: isStrong)
        for ground in [Self.ground, Self.card] {
            #expect(Self.contrast(Quiet.words.color(isStrong: isStrong), on: ground) >= 4.5)
            #expect(Self.contrast(answer, on: ground) >= 4.5)
            // An answer kept while a slider moves.
            #expect(Self.contrast(answer.opacity(dimmed), on: ground) >= 4.5)
            #expect(Self.contrast(.white.opacity(dimmed), on: ground) >= 4.5)
        }
        for words in [Quiet.wordsOnTools.color(isStrong: isStrong), ToolLabel.red, answer, .white] {
            #expect(Self.contrast(words, on: Self.bubble) >= 4.5)
        }
        #expect(Self.contrast(GraphColors.label(isStrong: isStrong), on: Self.ground) >= 4.5)
        let pressed = Ink(KeyTone.execute.ground.opacity(KeyTone.pressed)).over(Self.ground)
        #expect(Self.contrast(KeyTone.execute.ink, on: pressed) >= 4.5)
    }

    @Test(arguments: [false, true])
    func marksCanBeSeen(isStrong: Bool) {
        for ground in [Self.ground, Self.card] {
            for curve in Self.curves { #expect(Self.contrast(curve, on: ground) >= 3) }
        }
        for region in Self.curves.map({ Ink($0.opacity(CurveStyle.shade)).over(Self.ground) }) {
            for curve in Self.curves { #expect(Self.contrast(curve, on: region) >= 3) }
            #expect(Self.contrast(GraphColors.axis(isStrong: isStrong), on: region) >= 3)
        }
        // The lines that tell a region from the ground with Increase Contrast.
        for curve in Self.curves {
            for ground in [Self.ground, Ink(curve.opacity(CurveStyle.shade)).over(Self.ground)] {
                #expect(Self.contrast(curve.opacity(CurveStyle.hatch), on: ground) >= 3)
            }
        }
        #expect(Self.contrast(GraphFrame.color(isStrong: isStrong), on: Self.ground) >= 3)
    }

    /// The edges that part a key and the edited line from the ground are only
    /// there with Increase Contrast, and the rules are faint without it.
    @Test func whatIsQuietIsStrongerWithIncreaseContrast() {
        let quiet: [Quiet] = [.words, .wordsOnTools, .divider, .rule, .toolRule, .cardEdge, .ring]
        for each in quiet { #expect(each.strong > each.opacity) }
        for each in quiet.filter({ $0 != .toolRule && $0 != .wordsOnTools }) {
            #expect(Self.contrast(each.color(isStrong: true), on: Self.ground) >= 3, "\(each)")
        }
        for each in [Quiet.words, .wordsOnTools] {
            #expect(Self.contrast(each.color(isStrong: true), on: Self.bubble) >= 7)
        }
        #expect(Self.contrast(Quiet.toolRule.color(isStrong: true), on: Self.bubble) >= 3)
        for tone in KeyTone.allCases where tone != .execute {
            #expect(Self.contrast(tone.edge, on: Self.ground) >= 3, "\(tone)")
        }
        #expect(KeyTone.dimmed(isStrong: true) > KeyTone.dimmed(isStrong: false))
        #expect(CurveStyle.faint(isStrong: true) > CurveStyle.faint(isStrong: false))
        for color in [GraphColors.grid, GraphColors.axis, GraphColors.label] {
            #expect(Self.contrast(color(true), on: Self.ground) > Self.contrast(color(false), on: Self.ground))
        }
    }
}
