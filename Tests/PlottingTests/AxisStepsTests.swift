import Testing

@testable import Plotting

/// Grid steps are 1, 2 or 5 times a power of ten at any zoom, far enough
/// apart for their labels.
struct AxisStepsTests {
    static func labels(_ span: ClosedRange<Double>, length: Double = 400, spacing: Double = 40) -> [String] {
        AxisSteps(over: span, length: length, spacing: spacing) { Double($0.text.count) * 7 + 8 }.marks.map(
            \.label.text)
    }

    @Test func theStepSuitsTheWindow() {
        #expect(Self.labels(-10...10) == ["−10", "−8", "−6", "−4", "−2", "0", "2", "4", "6", "8", "10"])
        #expect(Self.labels(-0.1...0.31, length: 300) == ["−0.1", "0", "0.1", "0.2", "0.3"])
        #expect(Self.labels(990...1_010, length: 200) == ["990", "995", "1000", "1005", "1010"])
        #expect(Self.labels(0...4e7, length: 150) == ["0", "2×10⁷", "4×10⁷"])
        #expect(Self.labels(0...2.5e-6, length: 400) == ["0", "5×10⁻⁷", "1×10⁻⁶", "1.5×10⁻⁶", "2×10⁻⁶", "2.5×10⁻⁶"])
    }

    /// Windows from the narrowest there is to the widest, about 0 and far
    /// from it.
    @Test func atAnyZoomTheMarksAreEvenInsideTheSpanAndRoomForTheirLabels() throws {
        var windows = 0
        for power in stride(from: -279, through: 279, by: 3) {
            for (length, offset) in [(1.0, 0.0), (2.3, 0.4), (7.9, -1_000), (4.4, 123_456.7)] {
                let unit = DecimalText.power(power)
                let lower = (offset - length / 2) * unit
                let upper = (offset + length / 2) * unit
                guard lower < upper, PlotWindow(across: lower...upper, upward: 0...1) != nil else { continue }
                windows += 1
                let steps = AxisSteps(over: lower...upper, length: 390, spacing: 44) { Double($0.text.count) * 7 }
                let marks = steps.marks
                try #require(marks.count >= 2 && marks.count <= 10, "\(lower) \(upper) \(marks.count)")
                let apart = (marks[1].value - marks[0].value) / (upper - lower) * 390
                #expect(apart > 43.9)
                for (mark, next) in zip(marks, marks.dropFirst()) {
                    #expect(abs((next.value - mark.value) / (upper - lower) * 390 - apart) < 0.01)
                    #expect(mark.value >= lower && next.value <= upper)
                }
                #expect(Set(marks.map(\.label.text)).count == marks.count)
            }
        }
        #expect(windows > 700)
    }

    @Test func aViewWithNoLengthHasNoMarks() {
        #expect(Self.labels(-10...10, length: 0).isEmpty)
    }
}
