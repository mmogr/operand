import Foundation

/// The icon's description, in the form Icon Composer reads and Xcode compiles
/// into the app: the ground, and the layers over it from the top one down.
enum Icon {
    /// The system's glass is off: over the line it dulls the amber, draws the
    /// line's edges again in white, and shows where its two layers meet. The
    /// ground is given for the dark look too, which would otherwise be the
    /// system's own black. In the tinted and clear looks the line is white, so
    /// the system's one colour is even along it.
    static let description = """
        {
          "fill-specializations" : [
            { "value" : \(ground) },
            { "appearance" : "dark", "value" : \(ground) }
          ],
          "groups" : [
            {
              "layers" : [
                { "fill-specializations" : \(line), \(picture(of: .over)) },
                { \(picture(of: .shadow)) },
                { "fill-specializations" : \(line), \(picture(of: .under)) }
              ],
              "shadow" : { "kind" : "none", "opacity" : 0 },
              "specular" : false,
              "translucency" : { "enabled" : false, "value" : 0 }
            }
          ],
          "supported-platforms" : { "squares" : [ "iOS" ] }
        }

        """

    private static let ground =
        #"{ "linear-gradient" : [ "\#(colour(Palette.groundTop))", "\#(colour(Palette.groundBottom))" ], "#
        + #""orientation" : { "start" : { "x" : 0.5, "y" : 0 }, "stop" : { "x" : 0.5, "y" : 1 } } }"#

    /// The line's own colours, and white where the system gives the one colour.
    private static let line =
        #"[ { "value" : "automatic" }, "#
        + #"{ "appearance" : "tinted", "value" : { "solid" : "\#(colour(SIMD3(repeating: 255)))" } } ]"#

    private static func picture(of layer: Layer) -> String {
        #""glass" : false, "image-name" : "\#(layer.file)", "name" : "\#(layer.rawValue)""#
    }

    private static func colour(_ channels: SIMD3<Double>) -> String {
        "srgb:" + (0..<3).map { String(format: "%.5f,", channels[$0] / 255) }.joined() + "1.00000"
    }
}
