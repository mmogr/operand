import SwiftUI

/// How far down from the top of their list the lines fade out, where there are more
/// above, so that none ends at a hard edge through the middle of a number beneath the
/// bar. Where the bar is at the side the lines go on to the top of the screen, and
/// it is 0.
struct LinesFade: ViewModifier {
    static let height = 12.0
    @Environment(\.linesFade) private var height
    /// Whether any line is above the list's top.
    @State private var hasMore = false

    /// The room in which they fade is a margin of what the list scrolls, so a line that
    /// is scrolled to is beneath it and is whole.
    func body(content: Content) -> some View {
        content
            .contentMargins(.top, height, for: .scrollContent)
            #if os(iOS)
                .onScrollGeometryChange(for: Bool.self) {
                    $0.contentOffset.y + $0.contentInsets.top > 0.5
                } action: {
                    hasMore = $1
                }
            #endif
            .mask {
                VStack(spacing: 0) {
                    if hasMore, height > 0 {
                        LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                            .frame(height: height)
                    }
                    Rectangle()
                }
            }
    }
}

/// The margin above the lines and beneath them. Above, what they fade in is a part of it.
struct LinesMargin: ViewModifier {
    static let height = 16.0
    @Environment(\.linesFade) private var fade

    func body(content: Content) -> some View {
        content.padding(.top, Self.height - fade).padding(.bottom, Self.height)
    }
}

extension EnvironmentValues {
    /// How far down from the top of their list the lines fade out.
    @Entry var linesFade = 0.0
}
