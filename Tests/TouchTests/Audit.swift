import XCTest

/// The system's own accessibility audit of what is on screen. It is made in tests that
/// have the main screens open already, as opening them takes longer than it does.
extension TouchTestCase {
    /// What the audit reports that is no fault, by what VoiceOver reads of the element or
    /// how that begins, or by `nil` where the audit names no element.
    private static let known: [(type: XCUIAccessibilityAuditType, label: String?)] = [
        // Both are read, and take no touch.
        (.hitRegion, "Worked out, the same as the line"), (.hitRegion, "Legend, "),
        // Which element is too small is not said. Those that are named are looked at.
        (.hitRegion, nil),
        // They are in a corner of their key, and grow as far as it has room. A press held
        // on the key shows each at its full size, with its name.
        (.dynamicType, "<>≤≥"),
        // The words of a point's label grow as the maths beside them does, by the system's
        // scale for a title, which is less than its scale for words alone.
        (.dynamicType, "Root"), (.dynamicType, "x ="), (.dynamicType, "y ="),
    ]

    private static func isKnown(_ issue: XCUIAccessibilityAuditIssue) -> Bool {
        known.contains { type, label in
            guard issue.auditType == type else { return false }
            return label.map { issue.element?.label.hasPrefix($0) == true } ?? (issue.element == nil)
        }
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
