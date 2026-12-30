import Keypad
import SwiftUI

/// Licences: Operand's own and where its source is, then each thing the app
/// carries, with its version, and the licence of each whole. What it lists, and
/// every licence, is read from the app's own files in `folder`.
struct LicencesScreen: View {
    static let title = "Licences"
    /// Where the source of the app is.
    static let source = "https://github.com/mmogr/operand"
    let folder: URL
    private let carried: [Carried]
    @Environment(\.dismiss) private var close

    init(folder: URL = Bundle.main.bundleURL) {
        self.folder = folder
        carried = Carried.list(in: folder)
    }

    var body: some View {
        List {
            Section {
                rows(.app)
                if let source = URL(string: Self.source) {
                    Link(Self.source, destination: source).foregroundStyle(KeypadView.amber)
                }
            } footer: {
                Text(
                    """
                    Operand is free software, licensed under version 3 of the GNU Affero General Public License \
                    and no other (AGPL-3.0-only). Its source is at the address above.
                    """)
            }
            Section("In the app") { rows(.carried) }
            Section("Built into CPython") { rows(.inCPython) }
        }
        .navigationTitle(Self.title)
        .closes(close)
        .navigationDestination(for: Carried.self) {
            LicenceView(name: $0.name, text: $0.licence(in: folder)).closes(close)
        }
    }

    private func rows(_ part: Carried.Part) -> some View {
        ForEach(carried.filter { $0.part == part }) { thing in
            NavigationLink(value: thing) { LabeledContent(thing.name, value: thing.version) }
        }
    }
}

/// One licence whole. Only the paragraphs on screen are laid out, as the longest
/// is some 60,000 characters, and VoiceOver reads them one at a time.
struct LicenceView: View {
    let name: String
    let text: LicenceText?

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                ForEach(Array(blocks.enumerated()), id: \.offset) { block($1) }
            }
            .padding()
        }
        .navigationTitle(name)
        #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
        #endif
    }

    private var blocks: [LicenceText.Block] { text?.blocks ?? [.words("This licence could not be read.")] }

    @ViewBuilder private func block(_ block: LicenceText.Block) -> some View {
        switch block {
        case .words(let words): Text(words).frame(maxWidth: .infinity, alignment: .leading)
        case .table(let lines):
            SidewaysScroll { _ in Text(lines).font(.callout.monospaced()).fixedSize() }
        case .rule: Divider()
        }
    }
}
