import Foundation
import Testing

@testable import Editor

struct SelectingGesturesTests {
    @Test func aDragMostlySidewaysSelectsAndAnyOtherIsLeftToScroll() {
        for sideways in [CGPoint(x: 11, y: 0), CGPoint(x: -11, y: 5), CGPoint(x: 11, y: -5)] {
            #expect(Sideways.isMostly(sideways))
        }
        for scroll in [CGPoint.zero, CGPoint(x: 0, y: 11), CGPoint(x: 10, y: 5), CGPoint(x: -8, y: -8)] {
            #expect(!Sideways.isMostly(scroll))
        }
    }
}
