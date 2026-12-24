import SwiftUI

extension Album {
    /// The color that stands out most on the cover. Used for the vinyl and the spine.
    @MainActor
    var mainColor: Color {
        // Grey until the real cover has loaded.
        if libraryID != nil { return ArtworkStore.artwork(for: self).color ?? colors.last ?? .gray }
        if let known = MainColorCache.colors[id] { return known }
        let color = UIImage(named: coverImageName)?.mainColor() ?? colors.last ?? .gray
        MainColorCache.colors[id] = color
        return color
    }
}

/// Remembers colors, so each cover is only measured once.
@MainActor
private enum MainColorCache {
    static var colors: [Int: Color] = [:]
}

extension UIImage {
    /// Shrinks the picture, sorts its pixels into groups of similar colors, and
    /// returns the average of the biggest group. Vivid colors count for more,
    /// so a small bright shape can win over a dull background.
    func mainColor() -> Color? {
        guard let image = cgImage else { return nil }
        let side = 40
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        let isDrawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(data: buffer.baseAddress, width: side, height: side,
                                          bitsPerComponent: 8, bytesPerRow: side * 4,
                                          space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
            return true
        }
        guard isDrawn else { return nil }
        return ColorCounter.mainColor(ofPixels: pixels).map {
            Color(red: $0.red, green: $0.green, blue: $0.blue)
        }
    }
}

enum ColorCounter {
    /// `pixels` holds red, green, blue and alpha, one after another, from 0 to 255.
    static func mainColor(ofPixels pixels: [UInt8]) -> (red: Double, green: Double, blue: Double)? {
        struct Group {
            var weight = 0.0, red = 0.0, green = 0.0, blue = 0.0
        }
        var groups: [Int: Group] = [:]
        var total = 0, white = 0

        for start in stride(from: 0, to: pixels.count - 3, by: 4) where pixels[start + 3] > 127 {
            let red = Double(pixels[start]) / 255
            let green = Double(pixels[start + 1]) / 255
            let blue = Double(pixels[start + 2]) / 255
            let vividness = max(red, green, blue) - min(red, green, blue)
            let weight = 0.25 + vividness
            total += 1
            if min(red, green, blue) > 0.8, vividness < 0.1 { white += 1 }

            // Six steps per color channel is coarse enough to group similar shades.
            let key = Int(red * 5.99) * 36 + Int(green * 5.99) * 6 + Int(blue * 5.99)
            var group = groups[key] ?? Group()
            group.weight += weight
            group.red += red * weight
            group.green += green * weight
            group.blue += blue * weight
            groups[key] = group
        }

        // A mostly white cover is white, whatever else is on it.
        if total > 0, Double(white) / Double(total) >= 0.5 { return (1, 1, 1) }

        guard let biggest = groups.values.max(by: { $0.weight < $1.weight }) else { return nil }
        return (biggest.red / biggest.weight,
                biggest.green / biggest.weight,
                biggest.blue / biggest.weight)
    }
}
