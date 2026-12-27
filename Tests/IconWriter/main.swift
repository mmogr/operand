import Foundation

// `make icon`: writes the app's icon, App/AppIcon.icon, at the path given, or
// at the icon's own path in the folder it is run from.
//
// A picture that already holds the pixels drawn is left as it is. The pixels
// are the same on every Mac, and how a PNG packs them is the system's to
// choose, so a macOS that packs them another way changes nothing.
let folder = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? "App/AppIcon.icon")
let assets = folder.appendingPathComponent("Assets")
try FileManager.default.createDirectory(at: assets, withIntermediateDirectories: true)
for layer in Layer.allCases {
    let file = assets.appendingPathComponent(layer.file)
    let pixels = layer.pixels()
    if Picture.read(file) != pixels { try Picture.write(pixels, to: file) }
}
try Data(Icon.description.utf8).write(to: folder.appendingPathComponent("icon.json"))
