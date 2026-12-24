import SwiftUI

/// The real cover of one album, and the color that stands out most on it.
/// Both are empty until the cover has loaded.
@MainActor
@Observable
final class Artwork {
    fileprivate(set) var image: UIImage?
    fileprivate(set) var color: Color?
    /// Why there is no cover, once every way to find one has failed.
    fileprivate(set) var problem: String?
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
    /// Covers being loaded now. An album is often on screen more than once.
    private static var loading: [Int: (size: Size, task: Task<Void, Never>)] = [:]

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

        if let current = loading[album.id], current.size.rawValue >= size.rawValue {
            await current.task.value
            return
        }
        let task = Task { await find(album, libraryID: libraryID, size: size, for: artwork) }
        loading[album.id] = (size, task)
        await task.value
        if loading[album.id]?.task == task { loading[album.id] = nil }
    }

    private static func find(_ album: Album, libraryID: UInt64, size: Size, for artwork: Artwork) async {
        for attempt in 0..<3 {
            if attempt > 0 { try? await Task.sleep(for: .seconds(attempt * 4)) }
            switch await firstCover(for: album, libraryID: libraryID, side: size.rawValue) {
            case .missing(let problem):
                artwork.problem = problem
            case .found(let image):
                // Unpacks and measures the picture in the background, so scrolling stays smooth.
                let (ready, color) = await Task.detached(priority: .userInitiated) {
                    let ready = image.preparingForDisplay() ?? image
                    return (ready, ready.mainColor())
                }.value
                artwork.problem = nil
                if artwork.image == nil || artwork.side < size.rawValue {
                    artwork.image = ready
                    artwork.side = size.rawValue
                }
                if artwork.color == nil { artwork.color = color }
                return
            }
        }
    }

    /// The iPhone can take very long to say that it has no cover. So it gets
    /// its own queue, where it can't hold up anything else.
    private static let phoneQueue = DispatchQueue(label: "phone-covers", qos: .userInitiated)

    /// Asks the iPhone and Apple's catalogue at the same time. The first cover wins.
    private static func firstCover(for album: Album, libraryID: UInt64, side: CGFloat) async -> CoverResult {
        let (answers, answer) = AsyncStream.makeStream(of: (source: String, result: CoverResult).self)
        phoneQueue.async {
            answer.yield(("iPhone", LibraryReader.cover(ofAlbum: libraryID, side: side)))
        }
        Task.detached {
            answer.yield(("Online", await OnlineCovers.shared.cover(for: album, side: Int(side))))
        }
        Task.detached {
            try? await Task.sleep(for: .seconds(90))
            answer.finish()
        }

        var problems = ["iPhone": "no answer", "Online": "no answer"]
        var count = 0
        for await (source, result) in answers {
            if case .missing(let problem) = result { problems[source] = problem } else { return result }
            count += 1
            if count == 2 { break }
        }
        return .missing(problems.sorted { $0.key > $1.key }.map { "\($0.key): \($0.value)" }.joined(separator: "\n"))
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
