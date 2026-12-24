import SwiftUI

/// The keypad's tabs in a row, each as wide as the others, with the one that
/// shows marked. A tap on one sends it to `choose`.
struct TabRow: View {
    let chosen: KeypadTab
    let choose: (KeypadTab) -> Void
    /// The row's height, which is less than a key's.
    static let height = 32.0

    var body: some View {
        HStack(spacing: 0) {
            ForEach(KeypadTab.allCases, id: \.self) { tab in
                Button {
                    choose(tab)
                } label: {
                    TabLabel(tab: tab, isChosen: tab == chosen)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(tab.name))
                .accessibilityAddTraits(tab == chosen ? .isSelected : [])
            }
        }
        .background(KeyTone.turning.ground, in: RoundedRectangle(cornerRadius: 10))
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isTabBar)
        .frame(height: Self.height)
    }
}

/// A tab's label, in amber with a frame while the tab is chosen.
private struct TabLabel: View {
    let tab: KeypadTab
    let isChosen: Bool

    var body: some View {
        Text(tab.label)
            .font(.footnote.weight(.semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .foregroundStyle(isChosen ? KeypadView.amber : .white.opacity(0.7))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background {
                if isChosen {
                    RoundedRectangle(cornerRadius: 9).fill(KeypadView.amber.opacity(0.16))
                    RoundedRectangle(cornerRadius: 9).strokeBorder(KeypadView.amber.opacity(0.6))
                }
            }
            .contentShape(Rectangle())
    }
}
