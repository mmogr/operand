import ExpressionCore
import SwiftUI
import Testing
import Worksheet

@testable import AppUI

/// What is said beside or beneath a line is set one way, whatever says it.
@MainActor struct SaidOfALineTests {
    private static let words = "A sentence that takes more than one row of a narrow phone."

    @Test func eachRowOfASentenceEndsAtTheRight() throws {
        let (first, last) = try Self.lastRow(of: SaidOfALine(Self.words), width: 260)
        #expect(last > 250 && first > 130, "from \(first) to \(last)")
    }

    @Test func aSentenceInPlaceOfAnAnswerAndOneBeneathItAreSetTheSameWay() throws {
        let names = [try #require(Name("a")), try #require(Name("b"))]
        let sentence = ConditionForm.sentence(of: names)
        let set = try Self.image(of: SaidOfALine(sentence), width: 200)
        let answer = AnswerView(form: nil, sentence: sentence, pointSize: 22, turn: nil)
        #expect(try Self.image(of: answer, width: 200).dataProvider?.data == set.dataProvider?.data)
        let condition = ConditionView(condition: .names(names))
        #expect(try Self.image(of: condition, width: 200).dataProvider?.data == set.dataProvider?.data)
    }

    private static func image(of view: some View, width: Double) throws -> CGImage {
        let framed = view.frame(width: width, alignment: .trailing).background(.black).environment(\.colorScheme, .dark)
        return try #require(ImageRenderer(content: framed).cgImage)
    }

    /// Where the ink of the lower half of a view of two rows starts and ends.
    private static func lastRow(of view: some View, width: Double) throws -> (first: Int, last: Int) {
        let image = try image(of: view, width: width)
        let (across, down) = (image.width, image.height)
        var bytes = [UInt8](repeating: 0, count: across * down)
        try bytes.withUnsafeMutableBytes { held in
            let context = try #require(
                CGContext(
                    data: held.baseAddress, width: across, height: down, bitsPerComponent: 8, bytesPerRow: across,
                    space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue))
            context.draw(image, in: CGRect(x: 0, y: 0, width: across, height: down))
        }
        let inked = (0..<across).filter { column in
            (down / 2 + 1..<down).contains { bytes[$0 * across + column] > 60 }
        }
        return (try #require(inked.first), try #require(inked.last))
    }
}
