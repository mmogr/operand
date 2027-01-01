import SwiftUI
import Worksheet

/// The Variables panel: each section's names and values, by section, as
/// `Worksheet.variables(in:)` lists them, each on a `VariableRow`. A tap on a name
/// sends its defining line to `reveal`, which scrolls the worksheet to it.
struct VariablesPanel: View {
    let sections: [SectionNames]
    /// Sent the line of a number wider than its row whose decimal is not known yet.
    var needsDecimal: (LineID) -> Void = { _ in }
    let reveal: (LineID) -> Void
    @Environment(\.dismiss) private var close

    var body: some View {
        List {
            if sections.allSatisfy(\.names.isEmpty) {
                Text("No line defines a name. A line such as x := 2 or f(x) = x² defines one for the lines below it.")
            }
            ForEach(sections.filter { !$0.names.isEmpty }, id: \.section) { section in
                Section {
                    ForEach(section.names, id: \.line) { variable in
                        VariableRow(variable: variable) {
                            needsDecimal(variable.line)
                        } choose: {
                            choose(variable)
                        }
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
