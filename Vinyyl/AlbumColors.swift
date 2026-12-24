import SwiftUI

/// The colors of an album's page: dark shades of the cover's main color, with
/// white text. Mostly white covers get a white page with black text instead.
struct AlbumColors {
    /// True for a white page.
    let isWhite: Bool
    /// The background fades from this...
    let top: Color
    /// ...to this darker shade.
    let bottom: Color
    /// Quieter text, such as the description. Tinted like the background.
    let quietText: Color
    /// Text on something white, such as the Play button and the strip.
    var textOnWhite: Color { isWhite ? .black : bottom }
    /// What `Color.primary` looks like on this page: white text on dark, black on white.
    var scheme: ColorScheme { isWhite ? .light : .dark }

    @MainActor
    init(album: Album) {
        let main = album.mainColor.resolve(in: EnvironmentValues())
        let color = SIMD3(Double(main.linearRed), Double(main.linearGreen), Double(main.linearBlue))
        isWhite = color.min() > Shade.white
        guard !isWhite else {
            top = .white
            bottom = .white
            quietText = .black.opacity(0.6)
            return
        }
        let top = Shade.page(color)
        let bottom = top * Shade.fade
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
    static let top = 0.17
    static let quietText = 0.84
    /// The bottom of the page has this much of the light at the top.
    static let fade = 0.6
    /// Covers this bright in every color count as white.
    static let white = 0.6
    /// The darkest a page gets: charcoal instead of black.
    static let darkest = 0.025

    /// How bright a color looks to the eye.
    static func brightness(_ color: SIMD3<Double>) -> Double {
        0.2126 * color.x + 0.7152 * color.y + 0.0722 * color.z
    }

    /// The color at the top of the page.
    static func page(_ color: SIMD3<Double>) -> SIMD3<Double> {
        let current = brightness(color)
        // Very dark colors come up a little, so you can tell which color it is.
        guard current < top else { return darken(color, to: top) }
        // Nearly black covers only go up to charcoal, or they would look too colorful.
        let lift = (top - current) * 0.4 * min(current / 0.03, 1)
        let lifted = current > 0 ? color * ((current + lift) / current) : color
        let grey = max(darkest - brightness(lifted), 0)
        return (lifted + SIMD3(repeating: grey)).clamped(lowerBound: .zero, upperBound: .one)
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
