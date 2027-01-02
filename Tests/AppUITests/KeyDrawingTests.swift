import Editor
import ExpressionCore
import MathLayout
import SwiftUI
import Testing

@testable import AppUI
@testable import Keypad

/// A template's key shows what the maths layout makes of the template, its
/// signs and its slots the same size as on every other key.
@MainActor
struct KeyDrawingTests {
    /// The lowest and narrowest key of the closed phone, inside its margins.
    private static let closed = CGSize(
        width: 57 - 2 * TemplateLabel.margin.width, height: 46 - 2 * TemplateLabel.margin.height)

    private let setting: KeySetting
    private let templates: [Key]

    init() throws {
        setting = KeySetting(font: try #require(MathFont.stixTwo))
        templates = KeyTable.keys.filter { $0.template != nil }
    }

    private func face(_ key: Key, in room: CGSize) throws -> KeyFace {
        KeyFace(try #require(key.template), setting, in: room, pointSize: KeySetting.pointSize)
    }

    @Test func everyTemplatesKeyIsDrawnByTheMathsLayoutAtOneSizeAndFitsIt() throws {
        #expect(Set(templates.map(\.name)).count == 17)
        for key in templates {
            let whole = MathLayout.Layout(try #require(key.template), metrics: setting.metrics).pieces
            let closed = try face(key, in: Self.closed)
            #expect(Set(closed.pieces).isSubset(of: whole), "\(key.name)")
            #expect(closed.pointSize == KeySetting.pointSize, "\(key.name) is drawn smaller than the others")
            #expect(closed.frame.width * closed.pointSize <= Self.closed.width, "\(key.name)")
            #expect(closed.frame.height * closed.pointSize <= Self.closed.height, "\(key.name)")
            for slot in closed.pieces where slot.kind == .emptySlot {
                #expect(abs(slot.frame.width * closed.pointSize - 7) < 0.01, "\(key.name)")
                #expect(abs(slot.frame.height * closed.pointSize - 8.75) < 0.01, "\(key.name)")
            }
        }
    }

    /// Each key shows its sign and the slots that tell it from the others, and
    /// the same ones at every size: a body is on no key.
    @Test func aTemplateIsToldFromTheOthersWithoutItsBodyAtEverySize() throws {
        let slots = [
            "definite integral": 2, "integral": 0, "sum": 3, "product": 3, "limit": 2, "derivative": 1, "matrix": 4,
            "fraction": 2, "root": 2, "power": 1, "square root": 1, "absolute value": 1, "e to a power": 1,
            "f of x": 0, "g of x": 0, "h of x": 0, "system of equations": 2,
        ]
        var shown: [[PieceKind]: String] = [:]
        for key in templates {
            let small = try face(key, in: CGSize(width: 12, height: 12))
            #expect(small.pointSize < KeySetting.pointSize, "\(key.name)")
            #expect(try face(key, in: CGSize(width: 400, height: 400)).pieces == small.pieces, "\(key.name)")
            let kinds = small.pieces.map(\.kind)
            #expect(kinds.count { $0 == .emptySlot } == slots[key.name], "\(key.name)")
            #expect(shown[kinds, default: key.name] == key.name)
            shown[kinds] = key.name
        }
    }

    /// The ink of each key is where the layout puts it, which holds the glyphs
    /// drawn to the metrics they were laid out by.
    @Test func whatIsDrawnFillsWhatWasLaidOut() throws {
        for key in templates {
            let size = CGSize(width: 80, height: 60)
            let label = TemplateLabel(tree: try #require(key.template), setting: setting)
            let ink = try Self.ink(label.frame(width: size.width, height: size.height))
            let room = CGSize(
                width: size.width - 2 * TemplateLabel.margin.width,
                height: size.height - 2 * TemplateLabel.margin.height)
            let face = try face(key, in: room)
            #expect(abs(ink.height - face.frame.height * face.pointSize) <= 2, "\(key.name): \(ink.height)")
            #expect(abs(ink.midY - size.height / 2) <= 1.5, "\(key.name): \(ink.midY)")
            #expect(ink.width <= face.frame.width * face.pointSize + 1, "\(key.name): \(ink.width)")
            #expect(ink.width >= face.frame.width * face.pointSize - 6, "\(key.name): \(ink.width)")
        }
    }

    /// The bounds of what `view` draws, in points.
    private static func ink(_ view: some View) throws -> CGRect {
        let renderer = ImageRenderer(content: view.foregroundStyle(.white))
        renderer.scale = 2
        let image = try #require(renderer.cgImage)
        let data = try #require(image.dataProvider?.data)
        let bytes = try #require(CFDataGetBytePtr(data))
        let step = image.bitsPerPixel / 8
        var ink = CGRect.null
        for row in 0..<image.height {
            for column in 0..<image.width {
                let pixel = bytes + row * image.bytesPerRow + column * step
                if (0..<step).contains(where: { pixel[$0] > 100 }) {
                    ink = ink.union(CGRect(x: Double(column) / 2, y: Double(row) / 2, width: 0.5, height: 0.5))
                }
            }
        }
        return ink
    }
}
