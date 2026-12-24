import SwiftUI

/// The colors of an album's page: dark shades of the cover's main color.
struct AlbumColors {
    /// The background fades from this...
    let top: Color
    /// ...to this darker shade.
    let bottom: Color
    /// Quieter text, such as the description. Tinted like the background.
    let quietText: Color

    @MainActor
    init(album: Album) {
        let main = album.mainColor.resolve(in: EnvironmentValues())
        let color = SIMD3(Double(main.linearRed), Double(main.linearGreen), Double(main.linearBlue))
        let top = Shade.darken(color, to: Shade.top)
        let bottom = Shade.darken(color, to: Shade.bottom)
        self.top = Self.color(top)
        self.bottom = Self.color(bottom)
        self.quietText = Self.color(Shade.tint(of: color, brightness: Shade.quietText))
    }

    private static func color(_ value: SIMD3<Double>) -> Color {
        Color(.sRGBLinear, red: value.x, green: value.y, blue: value.z)
    }
}

/// Works out how dark a color must be for white text to stay easy to read.
/// Colors here hold the real amounts of red, green and blue light, from 0 to 1.
enum Shade {
    /// Brightness limits, from 0 (black) to 1 (white). Lower is darker.
    static let top = 0.11
    static let bottom = 0.06
    static let quietText = 0.65

    /// How bright a color looks to the eye.
    static func brightness(_ color: SIMD3<Double>) -> Double {
        0.2126 * color.x + 0.7152 * color.y + 0.0722 * color.z
    }

    /// Dims a color until it is no brighter than the limit. Keeps its hue.
    static func darken(_ color: SIMD3<Double>, to limit: Double) -> SIMD3<Double> {
        let current = brightness(color)
        return current > limit ? color * (limit / current) : color
    }

    /// A pale version of a color, such as light blue from blue.
    static func tint(of color: SIMD3<Double>, brightness target: Double) -> SIMD3<Double> {
        let strongest = color.max()
        let vivid = strongest > 0 ? color / strongest : SIMD3(repeating: 1)
        let pastel = (vivid + SIMD3(repeating: 1)) / 2
        let current = brightness(pastel)
        guard current < target else { return darken(pastel, to: target) }
        // Mix in white until it is bright enough.
        let white = (target - current) / (1 - current)
        return pastel * (1 - white) + SIMD3(repeating: white)
    }
}
