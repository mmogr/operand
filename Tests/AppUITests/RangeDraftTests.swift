import Testing
import Worksheet

@testable import AppUI

/// The ends of a slider's range as they are typed: what is a range is taken,
/// and what is not stays as it is with the reason.
struct RangeDraftTests {
    @Test func endsThatAreARangeAreTakenOnceAndShownWithAMinusSign() throws {
        var draft = RangeDraft(.starting)
        #expect(draft.lower == "−10" && draft.upper == "10")
        #expect(draft.taken(over: .starting) == nil && draft.refusal == nil)
        draft.lower = "-2.50"
        let range = try SliderRange(from: "-2.5", to: "10")
        #expect(draft.taken(over: .starting) == range)
        #expect(draft.lower == "−2.5" && draft.taken(over: range) == nil)
    }

    /// From −10 to 10 to 20 to 30, one end at a time.
    @Test func endsThatAreNoRangeStayWithTheReasonUntilEitherIsPutRight() throws {
        var draft = RangeDraft(.starting)
        draft.lower = "20"
        #expect(draft.taken(over: .starting) == nil && draft.refusal == .reversed && draft.lower == "20")
        draft.upper = "20"
        #expect(draft.taken(over: .starting) == nil && draft.refusal == .empty)
        draft.upper = "twenty"
        #expect(draft.taken(over: .starting) == nil && draft.refusal == .notNumbers)
        draft.upper = "30"
        #expect(draft.taken(over: .starting) == (try SliderRange(from: "20", to: "30")) && draft.refusal == nil)
    }
}
