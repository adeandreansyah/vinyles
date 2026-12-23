import SwiftUI

// Made-up content so the screen has something to show.
// Your real Apple Music albums replace this in step 2 of the plan.

struct Album: Identifiable, Equatable {
    let id: Int
    let title: String
    let artist: String
    let song: String
    /// Colors for the stand-in cover.
    let colors: [Color]
    var vinyl: Vinyl = .black

    enum Vinyl {
        case black
        case pinkMarble
    }

    /// Add an image with this name to Assets to replace the stand-in cover.
    var coverImageName: String { "cover-\(id)" }
    /// Add an image with this name to Assets to give the album its own vinyl.
    var vinylImageName: String { "vinyl-\(id)" }
}

struct Shelf: Identifiable {
    let id: Int
    let name: String
    let albumCount: Int
    /// The covers in the stack, from back to front.
    let covers: [Album]
}

enum SampleData {
    static let albums: [Album] = [
        Album(id: 1, title: "you seem pretty sad for a girl so in love", artist: "Olivia Rodrigo",
              song: "the cure", colors: [rgb(0x5F8A9E), rgb(0x9DBAC0)], vinyl: .pinkMarble),
        Album(id: 2, title: "Album 2", artist: "Artist Name", song: "Song Title",
              colors: [rgb(0x2B2B2B), rgb(0x8C8C8C)]),
        Album(id: 3, title: "Album 3", artist: "Artist Name", song: "Song Title",
              colors: [rgb(0x2A1B45), rgb(0xC73E86)]),
        Album(id: 4, title: "Cry Baby", artist: "Vince Staples", song: "Song Title",
              colors: [rgb(0xC4003C), rgb(0xE0104C)]),
        Album(id: 5, title: "Album 5", artist: "Artist Name", song: "Song Title",
              colors: [rgb(0x4A4A12), rgb(0x8E8A2E)]),
        Album(id: 6, title: "Album 6", artist: "Artist Name", song: "Song Title",
              colors: [rgb(0x0F3D3E), rgb(0x2F8F83)]),
        Album(id: 7, title: "Album 7", artist: "Artist Name", song: "Song Title",
              colors: [rgb(0x7A3412), rgb(0xD9773A)]),
        Album(id: 8, title: "Album 8", artist: "Artist Name", song: "Song Title",
              colors: [rgb(0x1C2C5B), rgb(0x4C74C9)]),
        Album(id: 9, title: "Album 9", artist: "Artist Name", song: "Song Title",
              colors: [rgb(0x3B1F2B), rgb(0x9C4A5F)]),
        Album(id: 10, title: "Album 10", artist: "Artist Name", song: "Song Title",
              colors: [rgb(0x15321F), rgb(0x4E8B57)]),
        Album(id: 11, title: "Album 11", artist: "Artist Name", song: "Song Title",
              colors: [rgb(0x35255E), rgb(0x7F67C9)]),
        Album(id: 12, title: "Album 12", artist: "Artist Name", song: "Song Title",
              colors: [rgb(0x1E1E24), rgb(0x57606F)]),
    ]

    /// The albums in groups of four: one group per page.
    static let pages: [[Album]] = stride(from: 0, to: albums.count, by: 4).map {
        Array(albums[$0..<min($0 + 4, albums.count)])
    }

    static let shelves: [Shelf] = (0..<4).map { index in
        Shelf(id: index, name: "Shelf Name", albumCount: 10,
              covers: (0..<5).map { albums[(index * 3 + $0) % albums.count] })
    }

    private static func rgb(_ hex: UInt32) -> Color {
        Color(red: Double((hex >> 16) & 0xFF) / 255,
              green: Double((hex >> 8) & 0xFF) / 255,
              blue: Double(hex & 0xFF) / 255)
    }
}
