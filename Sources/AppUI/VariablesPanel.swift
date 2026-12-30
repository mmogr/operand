import Editor
import SwiftUI
import Worksheet

/// The Variables panel: each section's names and values, by section, as
/// `Worksheet.variables` lists them. A name whose definition failed shows
/// its sentence in place of a value. A tap on a name sends its defining
/// line to `reveal`, which scrolls the worksheet to it.
struct VariablesPanel: View {
    let sections: [SectionNames]
    let reveal: (LineID) -> Void
    /// The size of a name and of its value, in points at the default text size.
    private static let pointSize = 20.0
    @TextScale private var textScale
    @Environment(\.dismiss) private var close

    var body: some View {
        List {
            if sections.allSatisfy(\.names.isEmpty) {
                Text("No line defines a name. A line such as x := 2 or f(x) = x² defines one for the lines below it.")
            }
            ForEach(sections.filter { !$0.names.isEmpty }, id: \.section) { section in
                Section {
                    ForEach(section.names, id: \.line) { variable in
                        Button {
                            choose(variable)
                        } label: {
                            row(variable)
                        }
                        // One button, and not another in it that turns the value.
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text(Self.title(variable)))
                        .accessibilityValue(Text(Self.spoken(variable)))
                        .accessibilityHint(Text("Shows the line that defines it."))
                        .accessibilityAddTraits(.isButton)
                        .accessibilityAction { choose(variable) }
                        .accessibilityIdentifier("variable \(variable.name.text)")
                    }
                } header: {
                    if let heading = Self.heading(section, isAlone: sections.count == 1) { Text(heading) }
                }
            }
        }
        // The sheet's own background, and not a list's over it.
        .scrollContentBackground(.hidden)
        // A list leaves some 35 points above a first row that has no heading.
        .contentMargins(.top, 0, for: .scrollContent)
        .navigationTitle("Variables")
        #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
        #endif
        .closes(close)
    }

    /// The name, and a function's with its parameters: `f(x)`.
    static func title(_ variable: Variable) -> String {
        guard !variable.parameters.isEmpty else { return variable.name.text }
        return "\(variable.name.text)(\(variable.parameters.map(\.text).joined(separator: ", ")))"
    }

    /// What VoiceOver reads after the name: its value, or why it has none.
    nonisolated static func spoken(_ variable: Variable) -> String {
        variable.sentence ?? variable.value.map { AnswerView.spoken($0) } ?? ""
    }

    private func row(_ variable: Variable) -> some View {
        HStack {
            Text(Self.title(variable)).font(.system(size: Self.pointSize * textScale, design: .serif)).italic()
            // So that a value as wide as the row does not read as one with the name.
            Spacer(minLength: Self.pointSize * textScale / 2)
            if let sentence = variable.sentence {
                Text(sentence).font(.callout).multilineTextAlignment(.trailing)
            } else {
                AnswerView(form: variable.value, sentence: nil, pointSize: Self.pointSize, turn: nil)
            }
        }
        .contentShape(Rectangle())
    }

    /// Sends the line that defines `variable` to `reveal`.
    func choose(_ variable: Variable) {
        reveal(variable.line)
    }

    /// A section's heading: its title, or "Untitled section" when it has
    /// none, but no heading when it `isAlone` in the worksheet too.
    nonisolated static func heading(_ section: SectionNames, isAlone: Bool) -> String? {
        guard section.title.isEmpty else { return section.title }
        return isAlone ? nil : "Untitled section"
    }
}
