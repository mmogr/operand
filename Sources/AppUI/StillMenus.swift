import SwiftUI

extension View {
    /// In a debug build with `OPERAND_STILL_MENUS` in its environment, has the system
    /// change what it draws at once and not with an animation, for a test of touch
    /// that opens a menu of the bar's; and nothing otherwise.
    ///
    /// The first of those that a slow app opens can go on being animated for as long
    /// as it is open, as one does in an app of a single button too. XCTest waits a
    /// minute for that to end, before and after a touch.
    func stillMenusForATest() -> some View {
        onAppear {
            #if DEBUG && os(iOS)
                if ProcessInfo.processInfo.environment["OPERAND_STILL_MENUS"] != nil {
                    UIView.setAnimationsEnabled(false)
                }
            #endif
        }
    }
}
