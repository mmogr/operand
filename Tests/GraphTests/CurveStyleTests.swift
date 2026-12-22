import SwiftUI
import Testing

@testable import Graph

/// Twelve curves are each told from the others by a colour, a dash or both.
struct CurveStyleTests {
    @Test func twelveStylesDiffer() {
        let styles = (0..<12).map { CurveStyle(slot: $0) }
        for (index, style) in styles.enumerated() {
            for other in styles.dropFirst(index + 1) { #expect(style.color != other.color || style.dash != other.dash) }
        }
        #expect(styles[0].dash != styles[1].dash)
    }
}
