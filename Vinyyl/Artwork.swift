import SwiftUI

/// The real cover of one album, and the color that stands out most on it.
/// Both are empty until the cover has loaded.
@MainActor
@Observable
final class Artwork {
    fileprivate(set) var image: UIImage?
    fileprivate(set) var color: Color?
    /// The size of `image`, in pixels.
    @ObservationIgnored fileprivate var side: CGFloat = 0
}

/// Loads covers in the background and keeps the most recent ones.
@MainActor
enum ArtworkStore {
    enum Size: CGFloat {
        /// For the shelf and the grid.
        case regular = 600
        /// For the album page.
        case large = 1200
    }

    /// Covers use a lot of memory, so the oldest ones are let go.
    private static let limit = 100
    private static var artworks: [Int: Artwork] = [:]
    private static var recent: [Int] = []

    static func artwork(for album: Album) -> Artwork {
        if let known = artworks[album.id] { return known }
        let new = Artwork()
        artworks[album.id] = new
        return new
    }

    static func load(_ album: Album, size: Size) async {
        guard let libraryID = album.libraryID else { return }
        let artwork = artwork(for: album)
        keep(album.id)
        guard artwork.image == nil || artwork.side < size.rawValue else { return }

        // First from the iPhone, then online. Try again if the internet is slow.
        for attempt in 0..<3 {
            if attempt > 0 { try? await Task.sleep(for: .seconds(attempt * 3)) }
            guard !Task.isCancelled else { return }
            let needsColor = artwork.color == nil
            let side = size.rawValue
            let found = await Task.detached(priority: .userInitiated) { () -> (UIImage, Color?)? in
                var image = LibraryReader.cover(ofAlbum: libraryID, side: side)
                if image == nil { image = await OnlineCovers.shared.cover(for: album, side: Int(side)) }
                guard let image else { return nil }
                // Unpacks the picture here, so scrolling stays smooth.
                let ready = image.preparingForDisplay() ?? image
                return (ready, needsColor ? ready.mainColor() : nil)
            }.value
            guard let (image, color) = found else { continue }
            if artwork.image == nil || artwork.side < size.rawValue {
                artwork.image = image
                artwork.side = size.rawValue
            }
            if let color { artwork.color = color }
            return
        }
    }

    private static func keep(_ id: Int) {
        recent.removeAll { $0 == id }
        recent.append(id)
        guard recent.count > limit else { return }
        let oldest = artworks[recent.removeFirst()]
        oldest?.image = nil // The color is tiny, so that stays.
        oldest?.side = 0
    }
}
