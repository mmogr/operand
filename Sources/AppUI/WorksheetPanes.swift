import SwiftUI

/// The lines, the keypad and the graph, each where `layout` puts it in a
/// space `size`, which a phone's `fold` may cross from top to bottom. With
/// `hidesKeypad` the lines have the keypad's room too. Beside
/// the lines the graph ends where the fold begins, and they start where it
/// ends. With the graph above them, the two sides
/// are the system's arrangement container, which keeps them clear of the
/// fold of a phone half open; on the Mac, where the tests run, they are a
/// stack.
struct WorksheetPanes<Lines: View, Keypad: View, Graph: View>: View {
    let layout: ScreenLayout
    let size: CGSize
    let fold: ClosedRange<Double>?
    let hidesKeypad: Bool
    @ViewBuilder let lines: Lines
    @ViewBuilder let keypad: Keypad
    @ViewBuilder let graph: Graph

    /// The height of the keypad, or of the graph in its place. A hidden keypad
    /// leaves a point: the system draws a list that reaches its keyboard on
    /// beneath it, and takes the keyboard's room from that list before it makes
    /// it shorter again, so lines that fit the screen would go to its top.
    private var keypadHeight: Double {
        hidesKeypad && layout.showsKeypad ? 1 : layout.keypadHeight(width: size.width, height: size.height, fold: fold)
    }

    @ViewBuilder private var shownKeypad: some View {
        if hidesKeypad { Color.clear } else { keypad }
    }

    var body: some View {
        switch layout {
        case .linesOverKeypad, .linesOverGraph:
            VStack(spacing: 0) {
                lines
                Group {
                    if layout.showsKeypad { shownKeypad } else { graph }
                }
                .frame(height: keypadHeight)
            }
        case .besideGraph:
            let (end, start) = (
                ScreenLayout.graphEnd(width: size.width, fold: fold),
                layout.keypadStart(width: size.width, fold: fold)
            )
            HStack(spacing: start - end) {
                graph.frame(width: end)
                VStack(spacing: 0) {
                    lines
                    shownKeypad.frame(height: keypadHeight)
                }
            }
        case .graphOverLines:
            Split(share: 1 - keypadHeight / max(1, size.height)) {
                GeometryReader { space in
                    VStack(spacing: 0) {
                        graph.frame(height: space.size.height * ScreenLayout.graphShareAbove)
                        lines
                    }
                }
            } second: {
                shownKeypad
            }
        }
    }
}

/// Two views one above the other that fill the space, the first with `share` of
/// it, or each on its own side of a fold that is between them.
private struct Split<First: View, Second: View>: View {
    let share: Double
    @ViewBuilder let first: First
    @ViewBuilder let second: Second

    var body: some View {
        #if os(iOS)
            ArrangementView {
                first.splitArrangementLayoutRatio(share)
            } secondary: {
                second
            }
            .arrangementViewStyle(.split.axes(.vertical))
        #else
            GeometryReader { space in
                VStack(spacing: 0) {
                    first.frame(height: space.size.height * share)
                    second
                }
            }
        #endif
    }
}
