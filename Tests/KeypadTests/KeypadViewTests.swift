import Testing

@testable import Keypad

/// The keypad view draws every key of the table once, in rows of six
/// columns with no gap or overlap, and a press sends the key's action.
struct KeypadViewTests {
    /// Every face: each tab, and the letters in capitals.
    static let faces: [KeypadFace] = {
        var capitals = KeypadFace(tab: .letters)
        capitals.press(.keypad(.shift))
        return KeypadTab.allCases.map { KeypadFace(tab: $0) } + [capitals]
    }()

    /// The keys drawn for `face`.
    static func keys(_ face: KeypadFace) -> [Key] {
        KeypadArrangement.rows(face).flatMap { $0 }.compactMap(\.key)
    }

    /// Or is offered by one that is.
    @Test func everyKeyIsDrawnInOneCell() {
        for face in Self.faces { #expect(Set(Self.keys(face)).count == Self.keys(face).count, "\(face)") }
        let drawn = Set(Self.faces.flatMap(Self.keys))
        let held = drawn.flatMap(KeyTable.held)
        #expect(drawn.isDisjoint(with: held) && drawn.union(held) == Set(KeyTable.keys))
        #expect(drawn.count + held.count == KeyTable.keys.count)
    }

    @Test func eachRowCoversItsSixColumnsWithNoGapOrOverlap() {
        for face in Self.faces {
            let rows = KeypadArrangement.rows(face)
            #expect(rows.count == KeypadArrangement.rows)
            for row in rows {
                #expect(row.flatMap { Array($0.columns) } == Array(0..<KeypadArrangement.columns), "\(face)")
                #expect(row.allSatisfy { $0.key != nil }, "\(face)")
            }
        }
    }

    @Test func eachKeyIsDrawnWhereTheTablePlacesIt() {
        for face in Self.faces {
            for (index, row) in KeypadArrangement.rows(face).enumerated() {
                #expect(row.allSatisfy { $0.key?.place.row == index && $0.key?.place.columns == $0.columns })
            }
        }
    }

    /// The digits, the operations and what is beside them are the same keys
    /// in the same cells under every tab but the letters', which keeps the
    /// last row, backspace and next-slot.
    @Test func theLowerFourRowsAreTheSameUnderEveryTabButTheLetters() throws {
        let lower = KeypadArrangement.rows(KeypadFace()).suffix(4)
        #expect(lower.joined().compactMap(\.key).count == 23)
        for face in Self.faces where face.tab != .letters { #expect(KeypadArrangement.rows(face).suffix(4) == lower) }
        for face in Self.faces {
            let rows = KeypadArrangement.rows(face)
            #expect(rows.last == lower.last, "\(face)")
            for (row, name) in [(2, "backspace"), (3, "next slot")] {
                #expect(rows[row].last?.key?.name == name, "\(face)")
            }
        }
    }

    @Test func eachTabHasAnotherTwoRowsAboveTheDigits() {
        let above = KeypadTab.allCases.map { tab in
            KeypadArrangement.rows(KeypadFace(tab: tab)).prefix(2).flatMap { $0 }.compactMap(\.key?.label)
        }
        #expect(above[0] == ["□/□", "x□", "√□", "ⁿ√□", "(", ")", "|□|", "eˣ", "π", "e", "°", ","])
        #expect(above[1] == ["∫", "∫", "d/d□", "lim", "Σ", "Π", "[□]", "∞", "i", "!", "f(x) :="])
        #expect(
            above[2] == [
                "sin", "cos", "tan", "asin", "acos", "atan", "sinh", "cosh", "tanh", "asinh", "acosh", "atanh",
            ])
        #expect(above[3] == ["ln", "log", "exp", "cot", "sec", "csc", "gamma", "erf", "erfi", "besselj", "§"])
        #expect(above[4] == "abcdefghijkl".map(String.init))
    }

    @MainActor @Test func aPressSendsTheKeysAction() {
        final class Sent {
            var actions: [KeyAction] = []
        }
        for face in Self.faces {
            let sent = Sent()
            let view = KeypadView(face: face, send: { sent.actions.append($0) })
            let keys = Self.keys(face)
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
        for key in KeyTable.keys where key.place.part == .last { view.press(key) }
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
