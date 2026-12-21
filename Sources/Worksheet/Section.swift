/// A section of a worksheet: a title and the lines under it, in order. A
/// section starts the names afresh (`:=`, docs/spec.md).
public struct Section: Hashable, Sendable {
    /// The most Unicode scalars in a title, so a title takes at most four
    /// times as many bytes.
    public static let maximumTitleLength = 100

    public let id: SectionID
    /// What the section is called; it may be empty.
    public internal(set) var title: String
    public internal(set) var lines: [Line]

    /// Whether `text` can be a title: at most `maximumTitleLength` scalars
    /// on one line, with no control, format or line-breaking character but
    /// the zero-width joiner and non-joiner, which emoji and scripts such as
    /// Persian need, so a title is shown as it was given and stored as one
    /// line.
    public static func isTitle(_ text: String) -> Bool {
        text.unicodeScalars.count <= maximumTitleLength && text.unicodeScalars.allSatisfy(isAllowed)
    }

    private static func isAllowed(_ scalar: Unicode.Scalar) -> Bool {
        if scalar == "\u{200C}" || scalar == "\u{200D}" { return true }
        return switch scalar.properties.generalCategory {
        case .control, .format, .lineSeparator, .paragraphSeparator, .surrogate, .privateUse, .unassigned: false
        default: true
        }
    }
}

/// The identity of a section within its worksheet.
public struct SectionID: Hashable, Sendable {
    public let value: Int

    public init(_ value: Int) {
        self.value = value
    }
}
