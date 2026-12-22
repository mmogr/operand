import TestSupport
import Testing

/// The app is dark whatever the system is set to, as its screen is graphite
/// in both appearances. It declares so once, for every view, sheet and
/// control, in the project's definition, which `make check-project` holds
/// the committed Xcode project to.
struct AppearanceTests {
    @Test func theAppIsDarkWhateverTheSystemIsSetTo() throws {
        let lines = try CommittedFile.bytes("App/project.yml").split(separator: UInt8(ascii: "\n"))
        let setting = "INFOPLIST_KEY_UIUserInterfaceStyle: Dark".utf8
        #expect(lines.contains { $0.drop { $0 == UInt8(ascii: " ") }.elementsEqual(setting) })
    }
}
