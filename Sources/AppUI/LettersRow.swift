import Editor
import ExpressionCore
import Keypad
import SwiftUI
import Worksheet

/// The row above the keypad that asks which letters a system is solved for, in the place and
/// the dress of the one that asks what goes in place of a name (`ReplacementRow`): what the
/// line it adds will be called, which changes as they do, a key for each letter, ringed while
/// it is solved for, then Solve and Cancel, a cross in the largest text sizes. Where they do not
/// all fit on one row the letters have one to themselves, over the keypad, and scroll sideways
/// where that is too narrow.
struct LettersRow: View {
    let session: Session
    let choice: LetterChoice
    let pointSize: Double
    @TextScale private var textScale
    @Environment(\.dynamicTypeSize) private var textSize

    /// What is said while no letter is chosen.
    static let nothingChosen = "Choose what to solve for"

    var body: some View {
        VStack(alignment: .leading, spacing: pointSize / 4) {
            OperationCaption(name: choice.offer?.badge ?? Self.nothingChosen, replacement: nil)
                .accessibilityIdentifier("letters caption")
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Self.gap) {
                    letters
                    Spacer(minLength: Self.gap)
                    buttons
                }
                VStack(alignment: .trailing, spacing: Self.gap) {
                    SidewaysScroll { _ in letters }.frame(maxWidth: .infinity, alignment: .leading)
                    buttons
                }
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(Color.white.opacity(0.06))
        .accessibilityElement(children: .contain)
    }

    private static let gap = 8.0

    private var letters: some View {
        HStack(spacing: Self.gap) {
            ForEach(choice.letters, id: \.self) { name in
                LetterKey(name: name, isChosen: choice.chosen.contains(name), size: pointSize * textScale) {
                    session.toggle(name)
                }
            }
        }
    }

    private var buttons: some View {
        HStack(spacing: Self.gap) {
            Button("Solve") { session.solveForChosen() }
                .buttonStyle(.borderedProminent)
                .foregroundStyle(KeypadView.graphite)
                .disabled(choice.offer == nil)
                .accessibilityLabel(Text(choice.offer?.badge ?? "Solve"))
            Button {
                session.stopAsking()
            } label: {
                if textSize.isAccessibilitySize { Image(systemName: "xmark") } else { Text("Cancel") }
            }
            .accessibilityLabel(Text("Cancel"))
            .buttonStyle(.bordered)
        }
        .tint(KeypadView.amber)
        .fixedSize()
    }
}

/// A letter of a system as a key, which a tap turns on or off: in amber and ringed while the
/// system is solved for it, as the level selected is in the bubble of tools.
private struct LetterKey: View {
    let name: Name
    let isChosen: Bool
    let size: Double
    let toggle: () -> Void

    var body: some View {
        Button(action: toggle) {
            (MathFont.stixTwo?.italic(name.text, size: size) ?? Text(name.text).italic())
                .padding(.horizontal, 10)
                .padding(.vertical, 3)
                // Little taller than the letter needs: with more, the row in the largest text took
                // some of the keypad's room on a phone as short as an iPhone SE.
                .frame(minWidth: 48, minHeight: 44)
                .background(Color.white.opacity(0.1), in: .rect(cornerRadius: 10))
                .overlay {
                    if isChosen { RoundedRectangle(cornerRadius: 10).strokeBorder(KeypadView.amber, lineWidth: 2) }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(isChosen ? AnyShapeStyle(KeypadView.amber) : AnyShapeStyle(.white))
        .accessibilityLabel(Text(name.text))
        .accessibilityAddTraits(isChosen ? .isSelected : [])
        .accessibilityHint(Text(isChosen ? "Leaves it as a letter." : "Solves for it."))
        .accessibilityIdentifier("letter \(name.text)")
    }
}
