import SwiftUI
import Testing

@testable import AppUI

/// Which phones are taken for ones that fold by the shape of their screens.
struct TurningTests {
    /// The screens of an iPhone Duo, closed and open, are; and none of another
    /// iPhone is, from the squarest iOS 27 has a simulator of, 375 by 667, to the
    /// longest.
    @Test(arguments: [
        (466.0, 678.0, true), (669, 951, true), (375, 667, false), (390, 844, false), (402, 874, false),
        (420, 912, false), (440, 956, false),
    ])
    func onlyTheScreensOfAnIPhoneDuoAreShapedToFoldEitherWayUp(_ width: Double, _ height: Double, _ folds: Bool) {
        #expect(Turning.isShapedToFold(CGSize(width: width, height: height)) == folds)
        #expect(Turning.isShapedToFold(CGSize(width: height, height: width)) == folds)
    }
}
