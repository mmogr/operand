import SwiftUI
import Worksheet

/// The Variables panel: each section's names and values, by section, as
/// `Worksheet.variables` lists them. A name whose definition failed shows
/// its sentence in place of a value. Words are white, as what is behind the system's
/// glass can be as light as a key. A tap on a name sends its defining
/// line to `reveal`, which scrolls the worksheet to it.
struct VariablesPanel: View {
    let sections: [SectionNames]
    let reveal: (LineID) -> Void

    var body: some View {
        List {
            if sections.allSatisfy(\.names.isEmpty) {
                Text("No line defines a name. A line such as x := 2 defines x for the lines below it.")
            }
            ForEach(sections.filter { !$0.names.isEmpty }, id: \.section) { section in
                Section(Self.heading(section)) {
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
                }
            }
        }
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
            Text(Self.title(variable)).font(.system(.title3, design: .serif)).italic()
            Spacer()
            if let sentence = variable.sentence {
                Text(sentence).font(.callout).multilineTextAlignment(.trailing)
            } else {
                AnswerView(form: variable.value, sentence: nil, pointSize: 20, turn: nil)
            }
        }
        .contentShape(Rectangle())
    }

    /// Sends the line that defines `variable` to `reveal`.
    func choose(_ variable: Variable) {
        reveal(variable.line)
    }

    /// A section's heading: its title, or "Untitled section" when it has
    /// none.
    nonisolated static func heading(_ section: SectionNames) -> String {
        section.title.isEmpty ? "Untitled section" : section.title
    }
}
