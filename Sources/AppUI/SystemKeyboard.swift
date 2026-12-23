import SwiftUI

/// The system's keyboard, which a section's title and the ends of a slider's
/// range are typed on. It covers half of a closed phone.
enum SystemKeyboard {
    /// Puts it away, if it is up. The field it was up for keeps what was
    /// typed.
    @MainActor static func putAway() {
        #if os(iOS)
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        #endif
    }
}
