import SwiftUI

/// The lines, the keypad and the graph, each where `layout` puts it in a
/// space `size`. In regular width with a graph the two sides
/// are the system's arrangement container, which keeps them clear of the
/// fold of a phone half open; on the Mac, where the tests run, they are a
/// stack.
struct WorksheetPanes<Lines: View, Keypad: View, Graph: View>: View {
    let layout: ScreenLayout
    let size: CGSize
    @ViewBuilder let lines: Lines
    @ViewBuilder let keypad: Keypad
    @ViewBuilder let graph: Graph

    private var keypadHeight: Double { layout.keypadHeight(width: size.width, height: size.height) }

    var body: some View {
        switch layout {
        case .linesOverKeypad, .linesOverGraph:
            VStack(spacing: 0) {
                lines
                Group {
                    if layout.showsKeypad { keypad } else { graph }
                }
                .frame(height: keypadHeight)
            }
        case .besideGraph:
            Split(axis: .horizontal, share: 1 - ScreenLayout.graphShareBeside) {
                VStack(spacing: 0) {
                    lines
                    keypad.frame(height: keypadHeight)
                }
            } second: {
                graph
            }
        case .graphOverLines:
            Split(axis: .vertical, share: 1 - keypadHeight / max(1, size.height)) {
                GeometryReader { space in
                    VStack(spacing: 0) {
                        graph.frame(height: space.size.height * ScreenLayout.graphShareAbove)
                        lines
                    }
                }
            } second: {
                keypad
            }
        }
    }
}

/// Two views that fill the space along `axis`, the first with `share` of it,
/// or each on its own side of the fold when there is one across that axis.
private struct Split<First: View, Second: View>: View {
    let axis: Axis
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
            .arrangementViewStyle(.split.axes(axis == .horizontal ? .horizontal : .vertical))
        #else
            GeometryReader { space in
                if axis == .horizontal {
                    HStack(spacing: 0) {
                        first.frame(width: space.size.width * share)
                        second
                    }
                } else {
                    VStack(spacing: 0) {
                        first.frame(height: space.size.height * share)
                        second
                    }
                }
            }
        #endif
    }
}
