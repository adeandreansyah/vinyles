import Foundation

/// Remembers which albums you have peeled open, so you only peel each one once.
struct OpenedAlbums: RawRepresentable, Equatable {
    private var ids: Set<Int> = []

    init() {}

    /// Saved as text, such as "1,4,7".
    init?(rawValue: String) {
        ids = Set(rawValue.split(separator: ",").compactMap { Int($0) })
    }

    var rawValue: String {
        ids.sorted().map(String.init).joined(separator: ",")
    }

    func contains(_ album: Album) -> Bool {
        ids.contains(album.id)
    }

    mutating func insert(_ album: Album) {
        ids.insert(album.id)
    }
}
