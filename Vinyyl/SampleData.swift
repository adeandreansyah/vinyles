import SwiftUI

// What an album, a song and a shelf are, and made-up ones for the simulator.
// On your iPhone, MusicLibrary fills these in from Apple Music.

struct Album: Identifiable, Hashable {
    let id: Int
    let title: String
    let artist: String
    /// Empty until the album is opened. See `MusicLibrary.withSongs`.
    var songs: [Song]
    /// Colors for the stand-in cover.
    let colors: [Color]
    var vinyl: Vinyl = .coverColor

    /// Its number in your Apple Music library. Made-up albums have none.
    var libraryID: UInt64?
    /// The number of one of its songs in Apple's catalogue, to find the cover online.
    var storeID: String?
    /// Its own number in Apple's catalogue, for albums found by searching.
    var catalogueID: Int?
    /// Where its cover is, for albums found by searching.
    var coverAddress: String?
    var songCount: Int?
    /// True if you have listened to any of its songs in Apple Music.
    var hasBeenPlayed = false

    // Shown on the album page. Anything unknown is left out.
    var genre: String?
    var releaseDate: String?
    var year: String?
    /// Details Apple does not share with apps that only read your library.
    var extras: Extras?

    struct Extras: Hashable {
        var about = """
            This is where the story of the album goes. It says who made it, what it \
            sounds like, and why it matters. This made-up text is only here to fill \
            the space.
            """
    }

    /// Made up for now, but always the same for the same album.
    var madeUpRating: (score: Int, count: Int) {
        let number = Int(UInt64(truncatingIfNeeded: id) % 9_973)
        return (72 + number * 7 % 27, 1_200 + number * 6_101 % 58_000)
    }

    enum Vinyl {
        /// Colored like the cover.
        case coverColor
        /// A special one, made by hand.
        case pinkMarble
    }

    /// Made up for the simulator. Its cover can only come from Assets.
    var isMadeUp: Bool { libraryID == nil && catalogueID == nil }

    /// Add an image with this name to Assets to replace the stand-in cover.
    var coverImageName: String { "cover-\(id)" }
    /// Add an image with this name to Assets to give the album its own vinyl.
    var vinylImageName: String { "vinyl-\(id)" }
}

struct Song: Identifiable, Hashable {
    /// Its place on the album, starting at 1.
    let id: Int
    let title: String
    var guest: String?
    var isExplicit = true
    let seconds: Int
    /// Its number in your Apple Music library.
    var libraryID: UInt64?
    /// Its number in Apple's catalogue, for songs found by searching.
    var storeID: String?

    func isSame(as other: Song) -> Bool {
        if let libraryID, libraryID == other.libraryID { return true }
        if let storeID, storeID == other.storeID { return true }
        return Words.simple(title) == Words.simple(other.title)
    }

    /// For an album without songs.
    static let none = Song(id: 0, title: "No song", isExplicit: false, seconds: 0)
}

/// What is on the turntable.
struct NowPlaying: Equatable {
    var album: Album
    var song: Song
    var isPlaying = false
}

struct Shelf: Identifiable {
    let id: Int
    let name: String
    let albums: [Album]

    /// The covers in the stack, from back to front.
    var covers: [Album] { Array(albums.prefix(5)) }
}

enum SampleData {
    static let albums: [Album] = plainAlbums.map {
        var album = $0
        album.genre = "Pop"
        album.releaseDate = "August 23, 2019"
        album.year = "2019"
        album.extras = Album.Extras()
        return album
    }

    private static let plainAlbums: [Album] = [
        Album(id: 1, title: "you seem pretty sad for a girl so in love", artist: "Olivia Rodrigo",
              songs: songs(first: "the cure"), colors: [rgb(0x9DBAC0), rgb(0x5F8A9E)], vinyl: .pinkMarble),
        Album(id: 2, title: "Album 2", artist: "Artist Name", songs: songs(),
              colors: [rgb(0x2B2B2B), rgb(0x8C8C8C)]),
        Album(id: 3, title: "Album 3", artist: "Artist Name", songs: songs(),
              colors: [rgb(0x2A1B45), rgb(0xC73E86)]),
        Album(id: 4, title: "Cry Baby", artist: "Vince Staples", songs: songs(),
              colors: [rgb(0xC4003C), rgb(0xE0104C)]),
        Album(id: 5, title: "Album 5", artist: "Artist Name", songs: songs(),
              colors: [rgb(0x4A4A12), rgb(0x8E8A2E)]),
        Album(id: 6, title: "Album 6", artist: "Artist Name", songs: songs(),
              colors: [rgb(0x0F3D3E), rgb(0x2F8F83)]),
        Album(id: 7, title: "Album 7", artist: "Artist Name", songs: songs(),
              colors: [rgb(0x7A3412), rgb(0xD9773A)]),
        Album(id: 8, title: "Album 8", artist: "Artist Name", songs: songs(),
              colors: [rgb(0x1C2C5B), rgb(0x4C74C9)]),
        Album(id: 9, title: "Album 9", artist: "Artist Name", songs: songs(),
              colors: [rgb(0x3B1F2B), rgb(0x9C4A5F)]),
        Album(id: 10, title: "Album 10", artist: "Artist Name", songs: songs(),
              colors: [rgb(0x15321F), rgb(0x4E8B57)]),
        Album(id: 11, title: "Album 11", artist: "Artist Name", songs: songs(),
              colors: [rgb(0x35255E), rgb(0x7F67C9)]),
        Album(id: 12, title: "Album 12", artist: "Artist Name", songs: songs(),
              colors: [rgb(0x1E1E24), rgb(0x57606F)]),
    ]

    static let shelves: [Shelf] = (0..<4).map { index in
        Shelf(id: index, name: "Shelf \(index + 1)",
              albums: (0..<10).map { albums[(index * 3 + $0) % albums.count] })
    }

    private static func songs(first: String = "Song 1") -> [Song] {
        (1...7).map { number in
            Song(id: number, title: number == 1 ? first : "Song \(number)",
                 guest: number == 3 ? "Guest Artist" : nil, seconds: 160 + number * 12)
        }
    }

    private static func rgb(_ hex: UInt32) -> Color {
        Color(red: Double((hex >> 16) & 0xFF) / 255,
              green: Double((hex >> 8) & 0xFF) / 255,
              blue: Double(hex & 0xFF) / 255)
    }
}
