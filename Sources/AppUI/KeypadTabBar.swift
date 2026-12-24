import Keypad
import SwiftUI

/// The keypad's tabs as the system's tab bar, over one view, `content`, that
/// stays as it is whichever is chosen. The system places the bar: in the strip
/// down the side of a phone folded shut or opened on its side, and at the foot
/// of the screen otherwise. The tabs themselves hold nothing, and say how far
/// the bar comes into the space, which `content` keeps clear of. On the Mac,
/// where the tests run, there is no bar.
struct KeypadTabBar<Content: View>: View {
    let chosen: KeypadTab
    /// Takes a tap on a tab, on the one that is chosen too.
    let choose: (KeypadTab) -> Void
    @ViewBuilder let content: Content
    /// The bottom insets of a tab, which has the bar in it, and of the space
    /// around the tabs, which does not.
    @State private var insetWithBar: CGFloat = 0
    @State private var inset: CGFloat = 0

    var body: some View {
        #if os(iOS)
            if without("tabs") {
                content
            } else {
            TabView(selection: Binding(get: { chosen }, set: { choose($0) })) {
                ForEach(KeypadTab.allCases, id: \.self) { tab in
                    Tab(value: tab) {
                        empty
                    } label: {
                        Image(uiImage: Self.picture(of: tab)).accessibilityLabel(Text(tab.name))
                    }
                }
            }
            .tint(KeypadView.amber)
            .onGeometryChange(for: CGFloat.self) {
                $0.safeAreaInsets.bottom
            } action: {
                inset = $0
            }
            // What the content draws outside its space would cover the bar, and
            // the room left for the bar takes no touch of its own.
            .overlay { content.clipped().contentShape(.rect).padding(.bottom, max(0, insetWithBar - inset)) }
            }
        #else
            content
        #endif
    }

    #if os(iOS)
        /// What a tab holds: the worksheet's colour, and no more.
        private var empty: some View {
            Color.clear
                .onGeometryChange(for: CGFloat.self) {
                    $0.safeAreaInsets.bottom
                } action: {
                    insetWithBar = $0
                }
                .background(KeypadView.graphite.ignoresSafeArea())
        }

        /// The tab's label drawn as a picture, since the bar down the side
        /// draws no words.
        private static func picture(of tab: KeypadTab) -> UIImage {
            let font = UIFont.systemFont(ofSize: 13, weight: .semibold)
            let text = NSAttributedString(string: tab.label, attributes: [.font: font])
            return UIGraphicsImageRenderer(size: text.size()).image { _ in text.draw(at: .zero) }
                .withRenderingMode(.alwaysTemplate)
        }
    #endif
}

/// Whether the probe of #366 leaves `part` out of the screen.
func without(_ part: String) -> Bool { probed("no-" + part) }

/// Whether the probe of #366 asks for `word`.
func probed(_ word: String) -> Bool {
    (ProcessInfo.processInfo.environment["OPERAND_PROBE"] ?? "").split(separator: " ").contains { $0 == word }
}
