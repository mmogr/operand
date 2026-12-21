import Testing

@testable import Keypad

/// The keypad view draws every key of the table once, in rows of six
/// columns with no gap or overlap, and a press sends the key's action.
struct KeypadViewTests {
    /// Every row the view can draw: the template row on each page, then the
    /// grid's.
    static var rows: [[KeypadArrangement.Cell]] {
        (0..<KeyTable.pageCount).map(KeypadArrangement.templateRow) + KeypadArrangement.grid
    }

    @Test func everyKeyIsDrawnInOneCell() {
        let drawn = Self.rows.flatMap { $0.compactMap(\.key) }
        #expect(drawn.count == KeyTable.keys.count)
        #expect(Set(drawn) == Set(KeyTable.keys))
    }

    @Test func eachRowCoversItsSixColumnsWithNoGapOrOverlap() {
        for row in Self.rows {
            let columns = row.flatMap { Array($0.columns) }
            #expect(columns == Array(0..<KeypadArrangement.columns))
        }
        #expect(KeypadArrangement.grid.count == KeypadArrangement.gridRows)
        #expect(KeypadArrangement.grid.allSatisfy { $0.allSatisfy { $0.key != nil } })
    }

    @Test func eachKeyIsDrawnWhereTheTablePlacesIt() {
        for (index, row) in KeypadArrangement.grid.enumerated() {
            #expect(row.allSatisfy { $0.key?.place.row == index && $0.key?.place.columns == $0.columns })
        }
        for page in 0..<KeyTable.pageCount {
            let keys = KeypadArrangement.templateRow(page: page).compactMap(\.key)
            #expect(keys.allSatisfy { $0.place.part == .templates(page: page) })
        }
        #expect(KeypadArrangement.templateRow(page: KeyTable.pageCount) == KeypadArrangement.templateRow(page: 0))
    }

    @MainActor @Test func aPressSendsTheKeysAction() {
        final class Sent {
            var actions: [KeyAction] = []
        }
        for page in 0..<KeyTable.pageCount {
            let sent = Sent()
            let view = KeypadView(page: page) { sent.actions.append($0) }
            let keys = (KeypadArrangement.templateRow(page: page) + KeypadArrangement.grid.flatMap { $0 })
                .compactMap(\.key)
            for key in keys { view.press(key) }
            #expect(sent.actions == keys.map(\.action))
        }
    }

    @MainActor @Test func aDisabledKeySendsNothing() {
        final class Sent {
            var actions: [KeyAction] = []
        }
        let sent = Sent()
        let view = KeypadView(page: 0, isEnabled: { $0 != .keypad(.execute) }, send: { sent.actions.append($0) })
        for key in KeyTable.keys where key.place.part == .grid { view.press(key) }
        #expect(!sent.actions.isEmpty && !sent.actions.contains(.keypad(.execute)))
    }

    @Test func keysThatShareALabelAreToldApartWhenDrawn() {
        for key in KeyTable.keys {
            let alike = KeyTable.keys.filter { $0.label == key.label && $0.limits == key.limits }
            #expect(alike.allSatisfy { $0.action == key.action && $0.name == key.name }, "\(key.name)")
        }
    }
}
