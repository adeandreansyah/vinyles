import UIKit

/// Finds covers in Apple's public music catalogue. Used when the iPhone has no
/// cover itself, which happens with albums that are streamed, not downloaded.
/// Only the album's catalogue number, or its title and artist, is sent to Apple.
actor OnlineCovers {
    static let shared = OnlineCovers()

    /// Where each cover is, by the album's library number.
    private var addresses: [UInt64: String] = [:]
    /// One lookup for many albums at once, because Apple limits how often you may ask.
    private var lookup: Task<[UInt64: String], Never>?
    private var nextSearch = Date.distantPast

    /// Gets ready for these albums. Nothing is sent until a cover is needed.
    private var albums: [Album] = []

    func use(_ albums: [Album]) {
        self.albums = albums
        lookup = nil
    }

    func cover(for album: Album, side: Int) async -> UIImage? {
        guard let id = album.libraryID, let address = await address(for: album, id: id) else { return nil }
        // The address ends in the size, such as "100x100bb.jpg".
        let sized = address.replacingOccurrences(of: "100x100", with: "\(side)x\(side)")
        guard let url = URL(string: sized), let data = await Self.data(from: url) else { return nil }
        return UIImage(data: data)
    }

    private func address(for album: Album, id: UInt64) async -> String? {
        if let known = addresses[id] { return known }
        if lookup == nil {
            let albums = albums
            lookup = Task { await Self.lookUp(albums) }
        }
        if let found = await lookup?.value[id] {
            addresses[id] = found
            return found
        }
        let found = await search(for: album)
        if let found { addresses[id] = found }
        return found
    }

    // MARK: By catalogue number

    private static func lookUp(_ albums: [Album]) async -> [UInt64: String] {
        var missing: [String: UInt64] = [:]
        for album in albums {
            if let storeID = album.storeID, let id = album.libraryID { missing[storeID] = id }
        }
        var found: [UInt64: String] = [:]
        // Your own country first. Some albums are only in another one.
        for country in [Locale.current.region?.identifier, "US"].compactMap({ $0 }) {
            let numbers = missing.keys.sorted()
            for start in stride(from: 0, to: numbers.count, by: 100) {
                let group = numbers[start..<min(start + 100, numbers.count)]
                let results = await results(from: "lookup", ["id": group.joined(separator: ","), "country": country])
                for result in results {
                    guard let number = result.trackId.map(String.init), let id = missing[number],
                          let address = result.artworkUrl100 else { continue }
                    found[id] = address
                    missing[number] = nil
                }
            }
        }
        return found
    }

    // MARK: By name

    private func search(for album: Album) async -> String? {
        // Wait for a turn: at most one search every three seconds.
        let turn = max(nextSearch, .now)
        nextSearch = turn.addingTimeInterval(3)
        try? await Task.sleep(for: .seconds(max(turn.timeIntervalSinceNow, 0)))
        guard !Task.isCancelled else { return nil }

        let country = Locale.current.region?.identifier ?? "US"
        let results = await Self.results(from: "search", ["term": "\(album.artist) \(album.title)", "entity": "album",
                                                          "limit": "5", "country": country])
        // Better no cover than the wrong one.
        let title = Self.simple(album.title), artist = Self.simple(album.artist)
        return results.first { result in
            let other = Self.simple(result.collectionName ?? "")
            guard Self.simple(result.artistName ?? "").contains(artist) else { return false }
            return !other.isEmpty && (other.hasPrefix(title) || title.hasPrefix(other))
        }?.artworkUrl100
    }

    /// Only letters and numbers, so "BULLY - DELUXE" matches "Bully (Deluxe)".
    private static func simple(_ text: String) -> String {
        text.lowercased().filter { $0.isLetter || $0.isNumber }
    }

    // MARK: Asking Apple

    private struct Answer: Decodable {
        let results: [Result]
    }

    private struct Result: Decodable {
        let trackId: Int?
        let collectionName: String?
        let artistName: String?
        let artworkUrl100: String?
    }

    private static func results(from service: String, _ question: [String: String]) async -> [Result] {
        var parts = URLComponents(string: "https://itunes.apple.com/\(service)")
        parts?.queryItems = question.map { URLQueryItem(name: $0.key, value: $0.value) }
        guard let url = parts?.url, let data = await data(from: url) else { return [] }
        return (try? JSONDecoder().decode(Answer.self, from: data))?.results ?? []
    }

    private static func data(from url: URL) async -> Data? {
        guard let (data, response) = try? await URLSession.shared.data(from: url),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return data
    }
}
