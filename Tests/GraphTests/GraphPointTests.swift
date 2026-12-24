import Testing

@testable import Graph

/// What is said of a point marked on a graph.
struct GraphPointTests {
    @Test func aPointSaysWhatItIs() {
        #expect(MadePoints.minimum.title == "Minimum" && MadePoints.meeting.title == "Intersection")
        #expect(
            MadePoints.made(
                [.minimum, .root], across: MadePoints.root().across.value, height: nil, at: .init(across: 0, height: 0)
            ).title == "Root and minimum")
        #expect(MadePoints.unknown.height == nil)
        #expect(MadePoints.root().id == MadePoints.root(isExact: false).id)
    }
}
