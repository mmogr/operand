import Keypad
import SwiftUI

/// The keypad's tabs as the system's tab bar, over one view, `content`, that
/// stays as it is whichever is chosen, with `toolbar` beside them. The system
/// places both: in the strip down the side of a phone folded shut or opened on
/// its side, the tabs beneath the toolbar, and at the foot and the top of the
/// screen otherwise. Each tab has a navigation stack with the toolbar in it and
/// nothing else: only then does the system put into the toolbar's menu what has
/// no room above the tabs. With one stack around the tabs it lays the toolbar
/// out as if there were none, and over them. The tabs say how far the bars come
/// into the space, which `content` keeps clear of. On the Mac, where the tests
/// run, there is no tab bar.
struct KeypadTabBar<Bar: ToolbarContent, Content: View>: View {
    let chosen: KeypadTab
    /// Whether the keypad is on screen. Without it no tab is amber, as none of their
    /// keys is there to be pressed.
    let showsKeys: Bool
    /// Takes a tap on a tab, on the one that is chosen too.
    let choose: (KeypadTab) -> Void
    @ToolbarContentBuilder let toolbar: Bar
    @ViewBuilder let content: Content
    /// The insets of a tab, which has the bars in it, and of the space around
    /// the tabs, which does not.
    @State private var insetsWithBars = EdgeInsets()
    @State private var insets = EdgeInsets()

    var body: some View {
        #if os(iOS)
            TabView(selection: Binding(get: { chosen }, set: { choose($0) })) {
                ForEach(KeypadTab.allCases, id: \.self) { tab in
                    Tab(value: tab) {
                        // The toolbar is white, and only the tab whose keys show is amber.
                        NavigationStack { empty.toolbar { toolbar } }.tint(.white)
                    } label: {
                        Image(uiImage: Self.picture(of: tab)).accessibilityLabel(Text(tab.name))
                    }
                }
            }
            .tint(showsKeys ? KeypadView.amber : .white)
            .onGeometryChange(for: EdgeInsets.self) {
                $0.safeAreaInsets
            } action: {
                insets = $0
            }
            // What the content draws outside its space would cover the bars, and
            // the room left for them takes no touch of its own. Beside bars at
            // the side the lines scroll on to the top of the screen. It waits for
            // the tab's insets, as lines laid out without them would then move.
            .overlay {
                if insetsWithBars != EdgeInsets() {
                    content
                        .safeAreaPadding(.top, isAtTheSide ? topInset : 0)
                        .clipped().contentShape(.rect)
                        .padding(.top, isAtTheSide ? 0 : topInset)
                        .padding(.bottom, tabsAtTheFoot)
                }
            }
        #else
            NavigationStack { content.toolbar { toolbar } }
        #endif
    }

    #if os(iOS)
        private var isAtTheSide: Bool { WorksheetToolbar.isAtTheSide(insets) }

        /// How far the bars, or no more than a margin, come in from the top.
        private var topInset: Double { max(0, insetsWithBars.top - insets.top) }

        /// The room the tabs take at the foot of the screen. Down the side they
        /// take none there. A tab says they do for a moment as a title begins to
        /// be typed, and the lines are not to move for that.
        private var tabsAtTheFoot: Double {
            isAtTheSide ? 0 : max(0, insetsWithBars.bottom - insets.bottom)
        }

        /// What a tab holds: the worksheet's colour, and no more.
        private var empty: some View {
            Color.clear
                .onGeometryChange(for: EdgeInsets.self) {
                    $0.safeAreaInsets
                } action: {
                    // A tab shown for the first time has none until it is laid
                    // out, and the content is not to move for that.
                    if $0 != EdgeInsets() { insetsWithBars = $0 }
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
