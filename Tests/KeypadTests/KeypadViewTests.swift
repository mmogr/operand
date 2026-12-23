import Testing

@testable import Keypad

/// The keypad view draws every key of the table once, in rows of six
/// columns with no gap or overlap, and a press sends the key's action.
struct KeypadViewTests {
    /// Every face: each page with each layer.
    static let faces = (0..<KeyTable.pageCount).flatMap { page in
        GridLayer.allCases.map { KeypadFace(page: page, layer: $0) }
    }

    /// The rows drawn for `face`: the template row, then the grid's.
    static func rows(_ face: KeypadFace) -> [[KeypadArrangement.Cell]] {
        [KeypadArrangement.templateRow(page: face.page, layer: face.layer)] + KeypadArrangement.grid(face.layer)
    }

    @Test func everyKeyIsDrawnInOneCell() {
        for face in Self.faces {
            let drawn = Self.rows(face).flatMap { $0.compactMap(\.key) }
            #expect(Set(drawn).count == drawn.count, "\(face)")
        }
        #expect(Set(Self.faces.flatMap { Self.rows($0).flatMap { $0.compactMap(\.key) } }) == Set(KeyTable.keys))
    }

    @Test func eachRowCoversItsSixColumnsWithNoGapOrOverlap() {
        for face in Self.faces {
            let rows = Self.rows(face)
            #expect(rows.count == KeypadArrangement.gridRows + 1)
            for row in rows {
                #expect(row.flatMap { Array($0.columns) } == Array(0..<KeypadArrangement.columns), "\(face)")
                #expect(row.allSatisfy { $0.key != nil }, "\(face)")
            }
        }
    }

    @Test func eachKeyIsDrawnWhereTheTablePlacesIt() {
        for face in Self.faces {
            for (index, row) in KeypadArrangement.grid(face.layer).enumerated() {
                #expect(
                    row.allSatisfy {
                        $0.key?.place.part == .grid(face.layer) && $0.key?.place.row == index
                            && $0.key?.place.columns == $0.columns
                    })
            }
            let keys = Self.rows(face)[0].compactMap(\.key)
            #expect(keys.prefix(3).allSatisfy { $0.place.part == .templates(page: face.page) })
            #expect(keys[3...4].allSatisfy { $0.place.part == .besideTemplates(face.layer) })
            #expect(keys.last?.action == .keypad(.nextPage))
        }
        #expect(
            KeypadArrangement.templateRow(page: KeyTable.pageCount, layer: .digits)
                == KeypadArrangement.templateRow(page: 0, layer: .digits))
    }

    @MainActor @Test func aPressSendsTheKeysAction() {
        final class Sent {
            var actions: [KeyAction] = []
        }
        for face in Self.faces {
            let sent = Sent()
            let view = KeypadView(face: face) { sent.actions.append($0) }
            let keys = Self.rows(face).flatMap { $0 }.compactMap(\.key)
            for key in keys { view.press(key) }
            #expect(sent.actions == keys.map(\.action))
        }
    }

    @MainActor @Test func aDisabledKeySendsNothing() {
        final class Sent {
            var actions: [KeyAction] = []
        }
        let sent = Sent()
        let view = KeypadView(
            face: KeypadFace(), isEnabled: { $0 != .keypad(.execute) }, send: { sent.actions.append($0) })
        for key in KeyTable.keys where key.place.part == .grid(.digits) { view.press(key) }
        #expect(!sent.actions.isEmpty && !sent.actions.contains(.keypad(.execute)))
    }

    @Test func keysThatShareALabelAreToldApartWhenDrawn() {
        for key in KeyTable.keys {
            let alike = KeyTable.keys.filter {
                $0.label == key.label && $0.limits == key.limits && $0.letter == key.letter
            }
            #expect(alike.allSatisfy { $0.action == key.action && $0.name == key.name }, "\(key.name)")
        }
    }
}
