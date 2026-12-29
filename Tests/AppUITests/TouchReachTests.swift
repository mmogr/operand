import Testing

@testable import AppUI

/// Where a line's maths and its answer take a touch, past what is drawn.
@MainActor
struct TouchReachTests {
    /// A row has as much above what is in it and beneath as the reach, so a touch
    /// is never the next row's. An answer beneath its line starts no nearer than the
    /// space between the two.
    @Test(arguments: [27.0, 30, 34]) func noReachGoesPastTheRowOrOntoTheMaths(pointSize: Double) {
        let answer = TouchReach.ofAnswer(pointSize: pointSize, side: TouchReach.side(fontSize: pointSize))
        #expect(Double(answer.bottom) == TouchReach.row(pointSize: pointSize))
        #expect(Double(answer.top) == TouchReach.between(pointSize: pointSize))
        #expect(answer.leading == answer.trailing && Double(answer.trailing) < LineToolsButton.gap)
    }
}
