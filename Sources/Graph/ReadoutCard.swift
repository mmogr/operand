import SwiftUI

/// The ground that what is said of a point is written on, over the graph,
/// after the marks of the curves it is on, if any are given.
public struct ReadoutCard<Words: View>: View {
    private let styles: [CurveStyle]
    private let words: Words
    @Environment(\.colorSchemeContrast) private var contrast

    public init(styles: [CurveStyle], @ViewBuilder words: () -> Words) {
        self.styles = styles
        self.words = words()
    }

    public var body: some View {
        HStack(spacing: 8) {
            if !styles.isEmpty {
                VStack(spacing: 4) {
                    ForEach(styles.indices, id: \.self) { CurveMark(styles[$0], isDrawn: true) }
                }
            }
            words.foregroundStyle(.white)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(GraphColors.ground.opacity(0.9), in: RoundedRectangle(cornerRadius: 10))
        .overlay { RoundedRectangle(cornerRadius: 10).stroke(GraphColors.axis(isStrong: contrast == .increased)) }
    }
}
