import SwiftUI
import Testing

@testable import AppUI

/// Where the legend's curves do not all fit, one is cut off at the end of the row.
@MainActor struct LegendRowTests {
    /// The five of a graph whose fifth began past the end of a row with nothing cut.
    @Test func whereTheyDoNotFitOneIsCutOffAtTheEnd() {
        let widths = [45.0, 63, 40, 90, 60]
        for shown in stride(from: 180.0, to: 400, by: 1) {
            let spacing = LegendRow.spacing(widths, in: shown)
            let whole = widths.reduce(0, +) + spacing * 4
            if whole <= shown {
                #expect(spacing == LegendRow.spacing)
                continue
            }
            var start = 0.0
            let isOneCut = widths.contains { width in
                defer { start += width + spacing }
                return start + LegendRow.part <= shown + 0.001 && start + width + LegendRow.hidden >= shown + 0.001
                    && start + width > shown
            }
            #expect(isOneCut && LegendRow.spacings.contains(spacing), "\(spacing) in \(shown)")
        }
    }

    @Test func whereTheyFitOrTheFirstIsTooWideTheyAreAsFarApartAsEver() {
        #expect(LegendRow.spacing([45], in: 300) == 20)
        #expect(LegendRow.spacing([45, 63], in: 300) == 20)
        #expect(LegendRow.spacing([400, 63], in: 300) == 20)
    }

    /// The row as it is drawn, with a gap where the next would begin.
    @Test func theRowIsLaidOutSo() throws {
        let row = LegendRow(shown: 230) { ForEach(0..<4) { _ in Color.red.frame(width: 60, height: 10) } }
        let spacing = LegendRow.spacing([60, 60, 60, 60], in: 230)
        let image = try #require(ImageRenderer(content: row).cgImage)
        #expect(Double(image.width) == (240 + spacing * 3).rounded(.up) && spacing == 28)
    }
}
