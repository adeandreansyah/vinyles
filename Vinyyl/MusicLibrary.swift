import MediaPlayer
import SwiftUI

/// The albums in your Apple Music library. In the simulator, which has no
/// music, it uses made-up albums instead.
@MainActor
@Observable
final class MusicLibrary {
    enum State {
        /// Not asked for permission yet.
        case needsPermission
        /// Permission was refused, or is blocked by Screen Time.
        case denied
        case loading
        /// `albums` can still be empty, if there is no music.
        case ready
    }

    private(set) var state = State.loading
    /// Newest first.
    private(set) var albums: [Album] = []
    /// One shelf per genre, the fullest first.
    private(set) var shelves: [Shelf] = []
    /// Exists once there are albums.
    private(set) var player: Player?

    private let usesSamples: Bool

    nonisolated static var isSimulator: Bool {
        #if targetEnvironment(simulator)
        true
        #else
        false
        #endif
    }

    init(usesSamples: Bool = MusicLibrary.isSimulator) {
        self.usesSamples = usesSamples
        guard usesSamples else { return }
        albums = SampleData.albums
        shelves = SampleData.shelves
        player = Player(library: self)
        state = .ready
    }

    /// Reads the library, if that is allowed. Also run when you come back to
    /// the app, so albums you just added show up.
    func refresh() async {
        guard !usesSamples else { return }
        switch MPMediaLibrary.authorizationStatus() {
        case .authorized: await load()
        case .notDetermined: state = .needsPermission
        default: state = .denied
        }
    }

    /// Shows Apple's question, then reads the library.
    func askForPermission() async {
        _ = await withCheckedContinuation { done in
            MPMediaLibrary.requestAuthorization { @Sendable status in done.resume(returning: status) }
        }
        await refresh()
    }

    private func load() async {
        // Reading a big library takes a moment, so it happens in the background.
        let found = await Task.detached(priority: .userInitiated) { LibraryReader.albums() }.value
        // Leave the shelf alone if nothing changed.
        if found.map(\.id) != albums.map(\.id) {
            albums = found
            shelves = Self.shelves(for: found)
            await OnlineCovers.shared.use(found)
        }
        if player == nil, !albums.isEmpty { player = Player(library: self) }
        state = .ready
    }

    /// The same album, with its songs. Songs are only read when needed,
    /// because reading all of them at the start would be slow.
    func withSongs(_ album: Album) -> Album {
        guard let libraryID = album.libraryID else { return album }
        var full = album
        let items = LibraryReader.items(inAlbum: libraryID)
        full.songs = items.enumerated().map { LibraryReader.song($1, position: $0 + 1, on: album) }
        full.hasBeenPlayed = items.contains { $0.playCount > 0 }
        return full
    }

    /// What you own that fits the search.
    func matches(for text: String) async -> LibraryMatches {
        let words = Words(text), albums = albums
        var result = LibraryMatches()
        // Titles first, then other albums by a matching artist.
        result.albums = albums.filter { words.match($0.title) }
            + albums.filter { !words.match($0.title) && words.match("\($0.title) \($0.artist)") }
        if usesSamples {
            result.songs = albums.flatMap { album in
                album.songs.filter { words.match($0.title) }
                    .map { FoundSong(song: $0, artist: $0.guest ?? album.artist, album: album) }
            }
        } else {
            result.songs = await Task.detached(priority: .userInitiated) {
                LibraryReader.songs(matching: words, text: text, on: albums)
            }.value
        }
        return result
    }

    /// Finds the album page to open. Your own copy is used if it has the song.
    func album(for found: FoundSong) -> Album {
        guard found.album.libraryID == nil,
              let own = albums.first(where: { $0.isSame(as: found.album) }).map(withSongs),
              own.songs.contains(where: { $0.isSame(as: found.song) }) else { return withSongs(found.album) }
        return own
    }

    func album(withLibraryID id: UInt64) -> Album? {
        albums.first { $0.libraryID == id }.map(withSongs)
    }

    private static func shelves(for albums: [Album]) -> [Shelf] {
        Dictionary(grouping: albums) { $0.genre ?? "Other" }
            .sorted { ($1.value.count, $0.key) < ($0.value.count, $1.key) }
            .prefix(12)
            .enumerated()
            .map { Shelf(id: $0, name: $1.key, albums: $1.value) }
    }
}

/// Reads albums and songs with Apple's MediaPlayer. Safe to use in the background.
enum LibraryReader {
    static func albums() -> [Album] {
        let found = (MPMediaQuery.albums().collections ?? []).compactMap { albumSongs in
            albumSongs.representativeItem.map { (item: $0, count: albumSongs.count) }
        }
        return found.sorted { $0.item.dateAdded > $1.item.dateAdded }.map { album($0.item, songCount: $0.count) }
    }

    /// Your songs with this in their title. At most 20.
    static func songs(matching words: Words, text query: String, on albums: [Album]) -> [FoundSong] {
        let songs = MPMediaQuery.songs()
        // Lets the iPhone narrow it down first, which is much faster.
        let first = query.split(separator: " ").first.map(String.init) ?? query
        songs.addFilterPredicate(MPMediaPropertyPredicate(value: first, forProperty: MPMediaItemPropertyTitle,
                                                          comparisonType: .contains))
        let known = Dictionary(albums.compactMap { album in album.libraryID.map { ($0, album) } },
                               uniquingKeysWith: { first, _ in first })
        return (songs.items ?? []).lazy
            .filter { words.match($0.title ?? "") }
            .compactMap { item in
                guard let album = known[item.albumPersistentID] else { return nil }
                return FoundSong(song: song(item, position: item.albumTrackNumber, on: album),
                                 artist: text(item.artist) ?? album.artist, album: album)
            }
            .prefix(20).map { $0 }
    }

    /// The songs of one album, in order.
    static func items(inAlbum id: UInt64) -> [MPMediaItem] {
        let query = MPMediaQuery.songs()
        query.addFilterPredicate(MPMediaPropertyPredicate(value: NSNumber(value: id),
                                                          forProperty: MPMediaItemPropertyAlbumPersistentID))
        return (query.items ?? []).sorted {
            ($0.discNumber, $0.albumTrackNumber) < ($1.discNumber, $1.albumTrackNumber)
        }
    }

    /// The cover saved on the iPhone, if there is one.
    static func cover(ofAlbum id: UInt64, side: CGFloat) -> CoverResult {
        guard let artwork = items(inAlbum: id).first?.artwork else { return .missing("no cover saved") }
        // Some covers only come in the size they were saved in.
        let image = artwork.image(at: CGSize(width: side, height: side)) ?? artwork.image(at: artwork.bounds.size)
        guard let image, image.size.width > 0 else { return .missing("empty cover") }
        return .found(image)
    }

    private static func album(_ item: MPMediaItem, songCount: Int) -> Album {
        let grey = [Color(white: 0.72), Color(white: 0.5)]
        var album = Album(id: Int(truncatingIfNeeded: item.albumPersistentID),
                          title: text(item.albumTitle) ?? "Unknown Album",
                          artist: text(item.albumArtist) ?? text(item.artist) ?? "Unknown Artist",
                          songs: [], colors: grey)
        album.libraryID = item.albumPersistentID
        album.songCount = songCount
        // Music you added yourself has no number, or 0.
        album.storeID = text(item.playbackStoreID).flatMap { $0 == "0" ? nil : $0 }
        album.genre = text(item.genre)
        if let date = item.releaseDate {
            album.year = date.formatted(.dateTime.year())
            album.releaseDate = date.formatted(.dateTime.month(.wide).day().year())
        }
        return album
    }

    static func song(_ item: MPMediaItem, position: Int, on album: Album) -> Song {
        let artist = text(item.artist)
        return Song(id: position,
                    title: text(item.title) ?? "Unknown Song",
                    // Only name the artist if it isn't the same as the album's.
                    guest: artist == album.artist ? nil : artist,
                    isExplicit: item.isExplicitItem,
                    seconds: Int(item.playbackDuration),
                    libraryID: item.persistentID)
    }

    private static func text(_ value: String?) -> String? {
        guard let value, !value.isEmpty else { return nil }
        return value
    }
}
