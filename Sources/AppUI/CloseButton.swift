import SwiftUI

extension View {
    /// Puts the system's close button in the bar of this page of a sheet, always at the
    /// same end, as Back is at the other. `close` is the sheet's own, as a page that was
    /// opened from another of the sheet has one that goes back.
    func closes(_ close: DismissAction) -> some View {
        #if os(iOS)
            toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { close() } }
            }
        #else
            self
        #endif
    }
}
