import SwiftUI

/// Searches Apple's public music catalogue. It is free and needs no account.
/// Only the words you search for are sent.
actor Catalogue {
    static let shared = Catalogue()

    enum Problem: Error {
        case offline
        /// Apple allows about 20 questions a minute.
        case busy
    }

    /// Answers are kept until the app closes, so going back costs nothing.
    private var known: [URL: [Item]] = [:]

    /// Artists and songs, in one question. The songs also say which albums there are.
    func quickSearch(_ text: String) async throws -> CatalogueMatches {
        let items = try await items("search", ["term": text, "media": "music", "entity": "song,musicArtist", "limit": "50"])
        return Self.matches(in: items)
    }

    /// More albums, for the full list of results.
    func albums(_ text: String) async throws -> [Album] {
        Self.matches(in: try await items("search", ["term": text, "entity": "album", "limit": "40"])).albums
    }

    /// One album for each of these artists, to use as their picture.
    func firstAlbums(ofArtists ids: [Int]) async throws -> [Int: Album] {
        guard !ids.isEmpty else { return [:] }
        let list = ids.map(String.init).joined(separator: ",")
        let items = try await items("lookup", ["id": list, "entity": "album", "limit": "1"])
        // Each artist is followed by their album. The album can have another main artist.
        var result: [Int: Album] = [:], artist: Int?
        for item in items {
            if item.wrapperType == "artist" { artist = item.artistId } else if let id = artist, let album = item.album {
                result[id] = album
            }
        }
        return result
    }

    /// Everything an artist released, newest first.
    func albums(byArtist id: Int) async throws -> [Album] {
        let items = try await items("lookup", ["id": "\(id)", "entity": "album", "limit": "200"])
        return items.sorted { ($0.releaseDate ?? "") > ($1.releaseDate ?? "") }.compactMap(\.album)
    }

    /// The songs on an album, in order.
    func songs(on album: Album) async throws -> [Song] {
        guard let id = album.catalogueID else { return [] }
        return try await items("lookup", ["id": "\(id)", "entity": "song", "limit": "200"])
            .filter { $0.isSong }
            .sorted { ($0.discNumber ?? 1, $0.trackNumber ?? 0) < ($1.discNumber ?? 1, $1.trackNumber ?? 0) }
            .enumerated()
            .compactMap { $1.song(position: $0 + 1, albumArtist: album.artist) }
    }

    private static func matches(in items: [Item]) -> CatalogueMatches {
        var result = CatalogueMatches()
        for item in items {
            if item.isSong {
                guard let artist = item.artistName, let album = item.album,
                      let song = item.song(position: item.trackNumber ?? 1, albumArtist: album.artist) else { continue }
                result.songs.append(FoundSong(song: song, artist: artist, album: album))
            } else if item.wrapperType == "artist" {
                guard let name = item.artistName else { continue }
                result.artists.append(Artist(name: name, catalogueID: item.artistId, genre: item.primaryGenreName))
            } else if let album = item.album {
                result.albums.append(album)
            }
        }
        return result
    }

    // MARK: Asking Apple

    private struct Answer: Decodable { let results: [Item] }

    struct Item: Decodable {
        let wrapperType: String?
        let kind: String?
        let artistId: Int?
        let collectionId: Int?
        let trackId: Int?
        let artistName: String?
        let collectionArtistName: String?
        let collectionName: String?
        let trackName: String?
        let artworkUrl100: String?
        let releaseDate: String?
        let primaryGenreName: String?
        let trackExplicitness: String?
        let trackCount: Int?
        let trackNumber: Int?
        let discNumber: Int?
        let trackTimeMillis: Int?
        let isStreamable: Bool?

        var isSong: Bool { kind == "song" && isStreamable != false }

        var album: Album? {
            guard let collectionId, let collectionName, let artistName else { return nil }
            var album = Album(id: collectionId, title: collectionName, artist: collectionArtistName ?? artistName,
                              songs: [], colors: [Color(white: 0.72), Color(white: 0.5)])
            album.catalogueID = collectionId
            album.coverAddress = artworkUrl100
            album.songCount = trackCount
            album.genre = primaryGenreName
            if let releaseDate, let date = try? Date(releaseDate, strategy: .iso8601) {
                album.year = String(releaseDate.prefix(4))
                album.releaseDate = date.formatted(.dateTime.month(.wide).day().year())
            }
            return album
        }

        func song(position: Int, albumArtist: String) -> Song? {
            guard let trackName, let trackId else { return nil }
            return Song(id: position, title: trackName,
                        guest: artistName == albumArtist ? nil : artistName,
                        isExplicit: trackExplicitness == "explicit",
                        seconds: (trackTimeMillis ?? 0) / 1000,
                        storeID: "\(trackId)")
        }
    }

    private func items(_ service: String, _ question: [String: String]) async throws -> [Item] {
        var parts = URLComponents(string: "https://itunes.apple.com/\(service)")
        let country = OnlineCovers.countries[0]
        parts?.queryItems = (question.sorted { $0.key < $1.key } + [("country", country)])
            .map { URLQueryItem(name: $0.0, value: $0.1) }
        // A plain "+" would be read as a space.
        let encoded = parts?.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        parts?.percentEncodedQuery = encoded
        guard let url = parts?.url else { return [] }
        if let answer = known[url] { return answer }

        for attempt in 0..<2 {
            if attempt > 0 { try await Task.sleep(for: .seconds(2)) }
            let data: Data, response: URLResponse
            do {
                (data, response) = try await URLSession.shared.data(from: url)
            } catch {
                try Task.checkCancellation()
                throw Problem.offline
            }
            // Apple says "403" or "429" when it gets too many questions.
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { continue }
            guard let answer = try? JSONDecoder().decode(Answer.self, from: data) else { continue }
            known[url] = answer.results
            return answer.results
        }
        throw Problem.busy
    }
}
