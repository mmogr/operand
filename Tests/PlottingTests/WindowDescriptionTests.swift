import Testing

@testable import Plotting

/// VoiceOver reads a window by its ends, no finer than can be seen.
struct WindowDescriptionTests {
    @Test func aWindowIsReadToAHundredthOfItsSpan() throws {
        let start = try #require(PlotWindow(across: -10...10, upward: -5.004...5.004))
        #expect(start.spoken(across: "x") == "x from minus 10 to 10, y from minus 5 to 5")
        let near = try #require(PlotWindow(across: 0.123456...0.223456, upward: 1e9...2e9))
        #expect(
            near.spoken(across: "t")
                == "t from 0.1235 to 0.2235, y from 1 times 10 to the power 9 to 2 times 10 to the power 9")
    }
}
