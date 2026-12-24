import SwiftUI
import Testing

@testable import Keypad

/// Where the keys a held key offers are, and which of them a finger is on.
struct HeldRowTests {
    /// A keypad of six columns of keys 50 wide and 40 high, 6 apart, as seen
    /// from the key in `column`.
    private static func row(over column: Int) -> HeldRow {
        let key = CGRect(x: 0, y: 0, width: 50, height: 40)
        let keypad = CGRect(x: Double(-6 - column * 56), y: -200, width: 342, height: 300)
        return HeldRow(4, over: key, within: keypad)
    }

    @Test func theRowIsOverTheKeyAndWithinTheKeypad() {
        // The row's left edge, in columns from the key.
        for (column, first) in [(0, 0), (1, -1), (4, -2), (5, -3)] {
            let frame = Self.row(over: column).frame
            #expect(frame == CGRect(x: Double(first * 56), y: -46, width: 218, height: 40), "\(column)")
        }
        // In the middle it is halfway between two columns.
        #expect(Self.row(over: 2).frame.midX == 25 && Self.row(over: 3).frame.midX == 25)
    }

    @Test func aFingerIsOnWhatIsUnderItAndAPressIsOnTheKeyUntilItLeaves() {
        let row = Self.row(over: 4)
        let places: [(CGPoint, HeldRow.Choice?)] = [
            (CGPoint(x: 25, y: 20), .key), (CGPoint(x: -15, y: 39), .key), (CGPoint(x: 25, y: 55), .key),
            (CGPoint(x: 25, y: 70), nil), (CGPoint(x: 80, y: 20), nil), (CGPoint(x: -87, y: -20), .offered(0)),
            (CGPoint(x: -31, y: -20), .offered(1)), (CGPoint(x: 25, y: -1), .offered(2)),
            (CGPoint(x: 81, y: -46), .offered(3)), (CGPoint(x: -130, y: -20), .offered(0)),
            (CGPoint(x: 125, y: -80), .offered(3)), (CGPoint(x: -140, y: -20), nil), (CGPoint(x: 25, y: -90), nil),
        ]
        for (place, choice) in places { #expect(row.choice(at: place) == choice, "\(place)") }
    }
}
