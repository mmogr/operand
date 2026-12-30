import Keypad
import SwiftUI

/// The tools for the edited line in a capsule of the system's glass, one row
/// high, with a thin rule between each two. Where they do not fit they scroll
/// sideways and fade at the edge they run past, and three dots after them open
/// a menu of them all (`MoreTools`). Delete stays at the end, but where the first
/// tool would not be whole beside it: there it is the last of the menu.
struct ToolsBubble: View {
    let tools: [LineTool]
    /// How tall it is, which `height(ofText:)` gives.
    let height: Double

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 0) {
                row
                bin
            }
            HStack(spacing: 0) {
                ZStack(alignment: .leading) {
                    // As narrow as the first tool, and no narrower.
                    if let first = others.first { ToolLabel(tool: first, height: height).fixedSize().hidden() }
                    scroll.frame(idealWidth: 0, maxWidth: .infinity, alignment: .leading)
                }
                MoreTools(tools: others, height: height)
                bin
            }
            HStack(spacing: 0) {
                scroll
                MoreTools(tools: tools, height: height)
            }
        }
        .padding(.horizontal, 6)
        .frame(height: height)
        .clipShape(Capsule())
        .contentShape(Capsule())
        .modifier(BubbleGlass())
        .accessibilityElement(children: .contain)
    }

    private var others: [LineTool] { tools.filter { $0.kind != .delete } }

    private var row: some View {
        HStack(spacing: 0) {
            ForEach(Array(others.enumerated()), id: \.offset) { index, tool in
                if index > 0 { ToolRule(height: height) }
                ToolLabel(tool: tool, height: height)
            }
        }
    }

    private var scroll: some View { SidewaysScroll { _ in row } }

    @ViewBuilder private var bin: some View {
        if let delete = tools.last(where: { $0.kind == .delete }) {
            ToolRule(height: height)
            ToolLabel(tool: delete, height: height).fixedSize()
        }
    }

    /// How tall a bubble is: a row of its text with some room around it, and no
    /// less than a finger needs.
    static func height(ofText line: Double) -> Double { max(44, line + 18) }
}

/// The three dots at the end of a bubble that does not hold all its tools, in
/// white as a level is: a tap opens a menu of every one, in the bubble's order,
/// with the levels of the path under a heading and a tick at the one selected.
/// A menu has no long press, so a tool's example is shown from the bubble alone.
struct MoreTools: View {
    let tools: [LineTool]
    let height: Double

    static let name = "All tools"

    var body: some View {
        Menu {
            ForEach(tools.filter { $0.kind == .reason }) { Text($0.text) }
            Section { items(tools.filter { $0.kind == .action }) }
            Section("Select") {
                ForEach(tools) { tool in
                    if case .level(let isSelected) = tool.kind {
                        Button(action: tool.action) {
                            if isSelected { Label(tool.text, systemImage: "checkmark") } else { Text(tool.text) }
                        }
                    }
                }
            }
            Section { items(tools.filter { $0.kind == .delete }) }
        } label: {
            Image(systemName: "ellipsis").modifier(ToolText(height: height))
        }
        .menuOrder(.fixed)
        .buttonStyle(.plain)
        .fixedSize()
        .accessibilityLabel(Text(Self.name))
        .accessibilityIdentifier("all tools")
    }

    private func items(_ tools: [LineTool]) -> some View {
        ForEach(tools) { tool in
            Button(tool.text, role: tool.kind == .delete ? .destructive : nil, action: tool.action)
                .accessibilityLabel(Text(tool.name ?? tool.text))
        }
    }
}

/// The thin rule between two tools.
private struct ToolRule: View {
    let height: Double

    var body: some View {
        Rectangle().fill(Quiet.toolRule).frame(width: 1, height: height * 0.45).accessibilityHidden(true)
    }
}

/// One tool, as tall as the bubble so all of its height takes the touch: in
/// amber if it does something, in white if it is a level of the path, ringed in
/// amber where that is the one selected, and Delete as a bin, in red, as no
/// other is, with no word, so the others have the room.
struct ToolLabel: View {
    let tool: LineTool
    let height: Double

    /// A red that reads on graphite.
    static let red = Color(red: 0xFF / 255, green: 0x8A / 255, blue: 0x80 / 255)

    var body: some View {
        switch tool.kind {
        case .reason:
            label.foregroundStyle(Quiet.wordsOnTools).accessibilityIdentifier(tool.id)
        case .action:
            if let hold = tool.hold {
                button.buttonStyle(BadgeStyle(hold: hold)).foregroundStyle(KeypadView.amber)
            } else {
                button.buttonStyle(.plain).foregroundStyle(KeypadView.amber)
            }
        case .level(let isSelected):
            button.buttonStyle(.plain)
                .overlay {
                    if isSelected {
                        Capsule().strokeBorder(KeypadView.amber, lineWidth: 1.5).padding(4).allowsHitTesting(false)
                    }
                }
                .accessibilityAddTraits(isSelected ? .isSelected : [])
        case .delete:
            Button(role: .destructive, action: tool.action) {
                Image(systemName: "trash").modifier(ToolText(height: height))
            }
            .buttonStyle(.plain)
            .foregroundStyle(Self.red)
            .accessibilityLabel(Text(tool.text))
            .accessibilityHint(Text("Removes the line."))
        }
    }

    private var label: some View { Text(tool.text).modifier(ToolText(height: height)) }

    private var button: some View {
        Button(action: tool.action) { label }
            .accessibilityLabel(Text(tool.name ?? tool.text))
            .accessibilityIdentifier(tool.id)
    }
}

/// The text of a tool and the room it takes a touch in.
private struct ToolText: ViewModifier {
    let height: Double

    func body(content: Content) -> some View {
        content.font(.callout).lineLimit(1).padding(.horizontal, 13).frame(minWidth: 44)
            .frame(height: height).contentShape(Rectangle())
    }
}

/// The system's glass, which goes by Reduce Transparency itself, as light as the
/// toolbar's. Its ground hides more than that does, so the maths it is over
/// does not show through as text. The Mac, where the tests run, has a plain one.
struct BubbleGlass: ViewModifier {
    static let ground = Color(red: 0x35 / 255, green: 0x37 / 255, blue: 0x3D / 255)

    func body(content: Content) -> some View {
        #if os(iOS)
            content.glassEffect(.regular.tint(Self.ground), in: .capsule)
        #else
            content.background(Capsule().fill(Self.ground))
        #endif
    }
}
