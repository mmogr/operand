import Testing

@testable import Keypad

/// A touch on a button that can be held is a press or a hold, never both.
struct HeldButtonTests {
    @Test func aHoldIsNoPressAsTheFingerLiftsAndTheNextTouchIsAPress() {
        var touch = HeldTouch()
        func lifts(afterAHold isHold: Bool, onTheKey: Bool = true) -> Bool? {
            touch.begins()
            if isHold { touch.isHeld() }
            return onTheKey ? touch.lifts() : nil
        }
        #expect(lifts(afterAHold: false) == true)
        #expect(lifts(afterAHold: true) == false)
        #expect(lifts(afterAHold: false) == true)
        // A finger that is held and then slides off lifts on nothing.
        #expect(lifts(afterAHold: true, onTheKey: false) == nil)
        #expect(lifts(afterAHold: false) == true)
    }
}
