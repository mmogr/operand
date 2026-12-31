import SwiftUI

/// What is said beside or beneath a line, set one way wherever it is and whatever
/// says it: in one size, quiet, each row ending at the right, where an answer
/// ends.
struct SaidOfALine: View {
    static let font = Font.footnote
    let words: String

    init(_ words: String) { self.words = words }

    var body: some View {
        Text(words).font(Self.font).foregroundStyle(Quiet.words).multilineTextAlignment(.trailing)
    }

    /// It in a row of its own, `end` short of the row's own end.
    func inItsOwnRow(end: Double) -> some View {
        frame(maxWidth: .infinity, alignment: .trailing).padding(.trailing, end)
    }
}
