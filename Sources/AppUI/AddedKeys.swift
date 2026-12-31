import Keypad
import SwiftUI

extension KeyTable {
    /// The keys on the keypad that its table has not: none, but in a debug build with
    /// `OPERAND_BRACE_KEY` in its environment the brace, so that a test of touch can
    /// type a system.
    static let addedForATest: [Key] = {
        #if DEBUG
            if ProcessInfo.processInfo.environment["OPERAND_BRACE_KEY"] != nil { return [system] }
        #endif
        return []
    }()
}
