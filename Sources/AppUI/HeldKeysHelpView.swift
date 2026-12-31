import Keypad
import SwiftUI

/// Help's entry on the keys that offer others while they are held: what each offers,
/// from the keypad's own table.
struct HeldKeysHelpView: View {
    nonisolated static let name = "Hold a key for more"
    static let words = "Hold a key with small signs in its corner, slide up to one of those and lift."

    /// A key that offers others, as Help says it and as VoiceOver reads it.
    struct Entry: Hashable {
        let text: String
        let spoken: String
    }

    static let entries = KeyTable.holding.map { key in
        let held = KeyTable.held(on: key)
        return Entry(
            text: "\(key.label) offers \(list(held.map(\.label)))",
            spoken: "\(key.name) offers \(list(held.map(\.name)))")
    }

    let pointSize: Double

    var body: some View {
        VStack(alignment: .leading, spacing: pointSize / 4) {
            OperationCaption(name: Self.name, replacement: nil)
            ForEach(Self.entries, id: \.self) { entry in
                Text(entry.text).accessibilityLabel(Text(entry.spoken))
            }
            Text(Self.words)
                .font(.callout)
                .foregroundStyle(Quiet.words)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }

    /// `words` as a list is written: "<, >, ≤ and ≥".
    private static func list(_ words: [String]) -> String {
        guard let last = words.last, words.count > 1 else { return words.first ?? "" }
        return "\(words.dropLast().joined(separator: ", ")) and \(last)"
    }
}
