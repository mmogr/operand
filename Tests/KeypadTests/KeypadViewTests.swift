import Testing

@testable import Keypad

/// The keypad view draws every key of the table once, in rows of six columns
/// or of nine with no gap or overlap, and a press sends the key's action.
struct KeypadViewTests {
    /// Every face: each tab, and the letters in capitals.
    static let faces: [KeypadFace] = {
        var capitals = KeypadFace(tab: .letters)
        capitals.press(.keypad(.shift))
        return KeypadTab.allCases.map { KeypadFace(tab: $0) } + [capitals]
    }()

    /// The keys drawn for `face`.
    static func keys(_ face: KeypadFace, _ arrangement: KeypadArrangement = .tall) -> [Key] {
        arrangement.rows(face).flatMap { $0 }.compactMap(\.key)
    }

    /// Or is offered by one that is.
    @Test(arguments: KeypadArrangement.allCases)
    func everyKeyIsDrawnInOneCell(_ arrangement: KeypadArrangement) {
        for face in Self.faces {
            let keys = Self.keys(face, arrangement)
            #expect(Set(keys).count == keys.count && Set(keys) == Set(Self.keys(face)), "\(face)")
        }
        let drawn = Set(Self.faces.flatMap { Self.keys($0, arrangement) })
        let held = drawn.flatMap(KeyTable.held)
        #expect(drawn.isDisjoint(with: held) && drawn.union(held) == Set(KeyTable.keys))
        #expect(drawn.count + held.count == KeyTable.keys.count)
    }

    @Test(arguments: [(KeypadArrangement.tall, 6, 6), (.wide, 4, 9)])
    func eachRowCoversItsColumnsWithNoGapOrOverlap(_ arrangement: KeypadArrangement, rows: Int, columns: Int) {
        for face in Self.faces {
            #expect(arrangement.rows(face).count == rows)
            for row in arrangement.rows(face) {
                #expect(row.flatMap { Array($0.columns) } == Array(0..<columns), "\(face)")
            }
        }
    }

    /// Every cell has a key but the last of the tab Calc's twelve, and the last two of
    /// More's.
    @Test(arguments: [(KeypadArrangement.tall, 1, 5), (.wide, 3, 2)])
    func theOnlyEmptyCellsAreAtTheEndOfCalcAndOfMore(_ arrangement: KeypadArrangement, row: Int, column: Int) {
        for face in Self.faces {
            let empty = arrangement.rows(face).enumerated().flatMap { row, cells in
                cells.filter { $0.key == nil }.map { KeyCell(row: row, column: $0.columns.lowerBound) }
            }
            let last = [KeyCell(row: row, column: column - 1), KeyCell(row: row, column: column)]
            #expect(empty == (face.tab == .calculus ? [last[1]] : face.tab == .more ? last : []), "\(face)")
        }
    }

    /// The digits, the operations and what is beside them are the same keys
    /// in the same cells under every tab but the letters', which keeps the
    /// last row, backspace and next-slot.
    @Test(arguments: [(KeypadArrangement.tall, 0), (.wide, 3)])
    func theLowerFourRowsAreTheSameUnderEveryTabButTheLetters(_ arrangement: KeypadArrangement, first: Int) {
        /// The last four rows from the digits' first column.
        func fixed(_ face: KeypadFace) -> [[KeypadArrangement.Cell]] {
            arrangement.rows(face).suffix(4).map { $0.filter { $0.columns.lowerBound >= first } }
        }
        let digits = fixed(KeypadFace())
        #expect(
            digits.map { $0.compactMap(\.key?.label).joined(separator: " ") }
                == ["7 8 9 ÷ x ⌫", "4 5 6 × y →", "1 2 3 − = :=", "0 . ans + EXE"])
        for face in Self.faces where face.tab != .letters { #expect(fixed(face) == digits) }
        for face in Self.faces where face.tab == .letters {
            let letters = fixed(face)
            #expect(letters.last == digits.last)
            #expect(letters[0].last?.key?.name == "backspace" && letters[1].last?.key?.name == "next slot")
        }
    }

    /// Beside the digits a tab's keys are read in the same order as above them.
    @Test func eachTabHasItsOwnTwelveCellsInOneOrder() {
        for tab in KeypadTab.allCases where tab != .letters {
            let above = KeypadArrangement.tall.rows(KeypadFace(tab: tab)).prefix(2).flatMap { $0 }
            let beside = KeypadArrangement.wide.rows(KeypadFace(tab: tab)).flatMap {
                $0.filter { $0.columns.upperBound <= 3 }
            }
            #expect(above.compactMap(\.key) == beside.compactMap(\.key), "\(tab)")
        }
        let above = KeypadTab.allCases.map { tab in
            KeypadArrangement.tall.rows(KeypadFace(tab: tab)).prefix(2).flatMap { $0 }.compactMap(\.key?.label)
        }
        #expect(above[0] == ["□/□", "x□", "√□", "ⁿ√□", "(", ")", "|□|", "eˣ", "ln", "π", "°", ","])
        #expect(above[1] == ["∫", "∫", "d/d□", "lim", "Σ", "Π", "[□]", "∞", "i", "!", "f(x)"])
        #expect(
            above[2] == [
                "sin", "cos", "tan", "asin", "acos", "atan", "sinh", "cosh", "tanh", "asinh", "acosh", "atanh",
            ])
        #expect(above[3] == ["log", "cot", "sec", "csc", "gamma", "erf", "erfi", "besselj", "§"])
    }

    @Test func theLettersRunAcrossTheKeypadInOrder() {
        func read(_ arrangement: KeypadArrangement) -> [String] {
            arrangement.rows(KeypadFace(tab: .letters)).map { $0.compactMap(\.key?.label).joined() }
        }
        #expect(read(.tall) == ["abcdef", "ghijkl", "mnopq⌫", "rstuv→", "⇧θwxyz", "0.ans+EXE"])
        #expect(read(.wide) == ["abcdefgh⌫", "ijklmnop→", "qrstuvwxy", "⇧θz0.ans+EXE"])
    }

    /// At the widths the keypad has on iPhone Duo: closed, beside the graph on
    /// its side, and upright. A key is never narrower than 44 points.
    @Test func theArrangementGoesByTheWidthAndLeavesEveryKeyWideEnough() {
        for (width, arrangement) in [
            (382.0, KeypadArrangement.tall), (372, .tall), (433.5, .tall), (579, .tall), (580, .wide), (669, .wide),
            (867, .wide),
        ] {
            #expect(KeypadArrangement(width: width) == arrangement, "\(width)")
            #expect(arrangement.columns(in: width).after >= 44, "\(width)")
        }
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
