import XCTest

/// The system's own accessibility audit of what is on screen. It is made in tests that
/// have the main screens open already, as opening them takes longer than it does.
extension TouchTestCase {
    /// What the label of an element is, for a report of it to be known.
    private enum Label {
        case exactly(String)
        case beginning(String)
        /// The audit names no element.
        case none

        func matches(_ element: XCUIElement?) -> Bool {
            switch self {
            case .exactly(let label): element?.label == label
            case .beginning(let start): element?.label.hasPrefix(start) == true
            case .none: element == nil
            }
        }
    }

    /// What the audit reports that is no fault, by what VoiceOver reads of the element or
    /// how that begins, or where the audit names no element.
    ///
    /// One more is not in the list. The audit says that words may be cut off, at every
    /// text size, where they are only drawn smaller than they are laid out. On an
    /// ordinary iPhone the system draws a sheet at half its height about 4% smaller,
    /// and there it said so of a section's heading in Variables, which wraps and grows
    /// with the text. On a closed iPhone Duo such a sheet is drawn at its own size. So
    /// a sheet is audited at its full height, where it is drawn at its own size on both
    /// and words that are cut off are still told of.
    private static let known: [(type: XCUIAccessibilityAuditType, label: Label)] = [
        // Both are read, and take no touch.
        (.hitRegion, .beginning("Worked out, the same as the line")), (.hitRegion, .beginning("Legend, ")),
        // Which element is too small is not said. Those that are named are looked at.
        (.hitRegion, .none),
        // The signs on = and the e on eˣ. They are in a corner of their key, and grow as
        // far as it has room. A press held on the key shows each at its full size, with its
        // name. The e is matched whole, as other labels begin with one.
        (.dynamicType, .beginning("<>≤≥")), (.dynamicType, .exactly("e")),
        // The words of a point's label grow as the maths beside them does, by the system's
        // scale for a title, which is less than its scale for words alone.
        (.dynamicType, .beginning("Root")), (.dynamicType, .beginning("x =")), (.dynamicType, .beginning("y =")),
    ]

    private static func isKnown(_ issue: XCUIAccessibilityAuditIssue) -> Bool {
        known.contains { type, label in issue.auditType == type && label.matches(issue.element) }
    }

    /// Fails for each fault the system's audit finds in what is on `screen`, called
    /// `name`.
    ///
    /// Contrast is left out. The audit reads it from pixels, and calls words faint that
    /// are 9 to 1 where maths or glass is beside them. `ContrastTests` works it out from
    /// the colours. Help, the other tabs of the keypad and the largest text size are not
    /// audited, for the time each takes.
    func audit(_ screen: Screen, _ name: String) {
        XCTContext.runActivity(named: "the audit of \(name)") { _ in
            do {
                try screen.app.performAccessibilityAudit(for: .all.subtracting(.contrast)) { issue in
                    if Self.isKnown(issue) { return true }
                    // The audit's own failure does not say on which screen, or of what.
                    let element = issue.element.map { "\($0.label), \($0.frame)" } ?? "no element"
                    XCTFail("On \(name): \(issue.compactDescription): \(element)")
                    return true
                }
            } catch {
                XCTFail("The audit of \(name) did not run: \(error)")
            }
        }
    }
}
