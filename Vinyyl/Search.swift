import Foundation

// What a search can find, and how the best matches come first.

/// Someone who makes music.
struct Artist: Identifiable, Hashable {
    let name: String
    /// Their number in Apple's catalogue. Unknown for music you added yourself.
    var catalogueID: Int?
    var genre: String?
    /// One of their albums. Apple doesn't share photos of artists with apps
    /// like this one, so a cover stands in.
    var album: Album?

    var id: String { Words.simple(name) }
}

/// A song, and the album it is on.
struct FoundSong: Identifiable, Hashable {
    let song: Song
    let artist: String
    let album: Album

    var id: String { "\(album.id)-\(song.libraryID ?? 0)-\(song.storeID ?? song.title)" }
}

enum SearchHit: Identifiable, Hashable {
    case album(Album)
    case artist(Artist)
    case song(FoundSong)

    var id: String {
        switch self {
        case .album(let album): "album-\(album.id)"
        case .artist(let artist): "artist-\(artist.id)"
        case .song(let song): "song-\(song.id)"
        }
    }

    var title: String {
        switch self {
        case .album(let album): album.title
        case .artist(let artist): artist.name
        case .song(let song): song.song.title
        }
    }
}

enum SearchFilter: String, CaseIterable, Identifiable {
    case all = "All", albums = "Albums", artists = "Artists", songs = "Songs"
    var id: Self { self }
}

/// Everything one search found, best matches first.
struct SearchResults: Equatable {
    var albums: [Album] = []
    var artists: [Artist] = []
    var songs: [FoundSong] = []
    /// The best match of all.
    var top: SearchHit?

    var isEmpty: Bool { albums.isEmpty && artists.isEmpty && songs.isEmpty }

    init() {}

    /// Puts your own music first, then Apple's catalogue, without doubles.
    init(query: String, library: LibraryMatches, catalogue: CatalogueMatches) {
        let words = Words(query)
        let catalogue = catalogue.fitting(words)
        // How many of the songs Apple found belong to each artist and album.
        // Apple finds well-known songs first, so this says what you most likely mean.
        var songsByArtist: [String: Int] = [:], songsOnAlbum: [Int: Int] = [:]
        for song in catalogue.songs {
            songsByArtist[Words.simple(song.artist), default: 0] += 1
            songsOnAlbum[song.album.id, default: 0] += 1
        }

        // Albums.
        var fromSongs: [Album] = []
        for song in catalogue.songs where !fromSongs.contains(where: { $0.id == song.album.id }) {
            fromSongs.append(song.album)
        }
        let known = fromSongs.enumerated().sorted {
            (songsOnAlbum[$1.element.id] ?? 0, $0.offset) < (songsOnAlbum[$0.element.id] ?? 0, $1.offset)
        }.map(\.element)
        albums = Self.merge(library: library.albums, catalogue: (known + catalogue.albums).filter {
            catalogue.isLoose || words.match("\($0.title) \($0.artist)")
        })

        // Artists.
        var people: [Artist] = []
        func add(_ artist: Artist) {
            guard let index = people.firstIndex(where: { $0.id == artist.id }) else { return people.append(artist) }
            // The same name twice: keep the first, and fill in what it lacks.
            people[index].catalogueID = people[index].catalogueID ?? artist.catalogueID
            people[index].genre = people[index].genre ?? artist.genre
            people[index].album = people[index].album ?? artist.album
        }
        for artist in catalogue.artists {
            var artist = artist
            artist.album = library.albums.first { !$0.isMadeUp && Words.simple($0.artist) == artist.id }
                ?? known.first { Words.simple($0.artist) == artist.id } ?? artist.album
            add(artist)
        }
        for album in library.albums where words.match(album.artist) {
            add(Artist(name: album.artist, genre: album.genre, album: album.isMadeUp ? nil : album))
        }
        artists = people.enumerated().sorted {
            (songsByArtist[$1.element.id] ?? 0, $0.offset) < (songsByArtist[$0.element.id] ?? 0, $1.offset)
        }.map(\.element)

        // Songs.
        var places: [String: Int] = [:]
        for song in library.songs + catalogue.songs {
            let key = Self.key(song)
            guard let place = places[key] else {
                places[key] = songs.count
                songs.append(song)
                continue
            }
            // The original instead of the cleaned-up version.
            if song.song.isExplicit, !songs[place].song.isExplicit, songs[place].song.libraryID == nil {
                songs[place] = song
            }
        }

        top = Self.best(for: words, in: self, songsByArtist: songsByArtist, songsOnAlbum: songsOnAlbum)
    }

    private static func key(_ song: FoundSong) -> String {
        Words.simple(song.song.title) + "/" + Words.simple(song.artist)
    }

    /// Your own copy of an album is used, unless you only have a few of its songs.
    static func merge(library: [Album], catalogue: [Album]) -> [Album] {
        var result: [Album] = [], places: [String: Int] = [:]
        for album in library + catalogue {
            let key = album.nameKey
            guard let place = places[key] else {
                places[key] = result.count
                result.append(album)
                continue
            }
            let known = result[place]
            if known.catalogueID == nil, album.catalogueID != nil,
               known.isMadeUp || (known.songCount ?? 0) < (album.songCount ?? 0) {
                result[place] = album
            }
        }
        return result
    }

    private static func best(for words: Words, in found: SearchResults,
                             songsByArtist: [String: Int], songsOnAlbum: [Int: Int]) -> SearchHit? {
        var choices: [(hit: SearchHit, score: Double)] = []
        for artist in found.artists.prefix(5) {
            let count = Double(songsByArtist[artist.id] ?? 0)
            choices.append((.artist(artist), count + (words.equal(artist.name) ? 3 : 0) + 0.5))
        }
        for album in found.albums.prefix(12) where words.match(album.title) {
            let count = Double(songsOnAlbum[album.id] ?? 0)
            choices.append((.album(album), count + (words.equal(album.shortTitle) ? 3 : 0)
                            + (album.isSingle ? -2 : 0) + (album.libraryID == nil ? 0 : 2)))
        }
        for (place, song) in found.songs.prefix(5).enumerated() where words.match(song.song.title) {
            choices.append((.song(song), (words.equal(song.song.title) ? 4 : 1) - Double(place) * 0.1))
        }
        // The first one wins if two are just as good.
        var best = choices.first
        for choice in choices.dropFirst() where choice.score > best?.score ?? 0 { best = choice }
        return best?.hit ?? found.songs.first.map(SearchHit.song) ?? found.albums.first.map(SearchHit.album)
    }

    /// The best matches of all kinds, for the "All" list: two songs, an album, an artist, and so on.
    var mixed: [SearchHit] {
        var songs = songs.prefix(12).map(SearchHit.song)[...]
        var others = Array(albums.prefix(6).map(SearchHit.album))[...]
        var people = Array(artists.prefix(4).map(SearchHit.artist))[...]
        var result: [SearchHit] = []
        while !songs.isEmpty || !others.isEmpty || !people.isEmpty {
            result += songs.prefix(2)
            songs = songs.dropFirst(2)
            if let next = others.popFirst() { result.append(next) }
            if let next = people.popFirst() { result.append(next) }
        }
        return result.filter { $0.id != top?.id }
    }

    /// Words you may be about to type.
    func suggestions(for query: String) -> [String] {
        let words = Words(query)
        // One of each kind in turn, so a long list of songs can't push the rest out.
        let names = [artists.map(\.name), albums.map(\.shortTitle), songs.map(\.song.title)]
            .map { $0.filter(words.match) }
        var result: [String] = [], seen: Set<String> = []
        for place in 0..<(names.map(\.count).max() ?? 0) {
            for list in names where list.indices.contains(place) {
                // "love (feat. Someone)" is not how anyone types it.
                let name = Album.withoutExtras(list[place])
                if words.match(name), seen.insert(Words.simple(name)).inserted { result.append(name) }
            }
        }
        // What you already typed is no help.
        return Array(result.filter { !words.equal($0) }.prefix(6))
    }
}

/// What your own library has for a search.
struct LibraryMatches {
    var albums: [Album] = []
    var songs: [FoundSong] = []
}

/// What Apple's catalogue has for a search.
struct CatalogueMatches {
    var albums: [Album] = []
    var artists: [Artist] = []
    var songs: [FoundSong] = []
    /// True if nothing really fits, so these are only guesses.
    var isLoose = false

    /// Leaves out Apple's looser guesses, unless there is nothing else. Those
    /// guesses help when you make a typing mistake.
    func fitting(_ words: Words) -> CatalogueMatches {
        var result = self
        result.artists = artists.filter { words.match($0.name) }
        result.albums = albums.filter { words.match("\($0.title) \($0.artist)") }
        result.songs = songs.filter { words.match("\($0.song.title) \($0.artist) \($0.album.title)") }
        let isEmpty = result.artists.isEmpty && result.albums.isEmpty && result.songs.isEmpty
        guard isEmpty else { return result }
        result = self
        result.isLoose = true
        return result
    }
}

/// The words of a search. Capitals, accents and signs don't matter.
struct Words {
    private let words: [String]
    private let whole: String

    init(_ text: String) {
        words = Self.split(text)
        whole = Self.simple(text)
    }

    /// True if every word is the start of a word in the name: "oli rod" fits "Olivia Rodrigo".
    func match(_ name: String) -> Bool {
        guard !words.isEmpty else { return false }
        let others = Self.split(name)
        return words.allSatisfy { word in others.contains { $0.hasPrefix(word) } }
    }

    func equal(_ name: String) -> Bool { !whole.isEmpty && Self.simple(name) == whole }

    /// Only letters and numbers.
    static func simple(_ text: String) -> String { split(text).joined() }

    private static func split(_ text: String) -> [String] {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .filter { !"'’‘".contains($0) } // "dont" finds "don't".
            .split { !$0.isLetter && !$0.isNumber }
            .map(String.init)
    }
}

extension Album {
    /// Apple writes "Olivia - Single" and "Olivia - EP".
    var isSingle: Bool { title.hasSuffix(" - Single") }
    var isShort: Bool { isSingle || title.hasSuffix(" - EP") }
    var shortTitle: String {
        for ending in [" - Single", " - EP"] where title.hasSuffix(ending) {
            return String(title.dropLast(ending.count))
        }
        return title
    }

    func isSame(as other: Album) -> Bool {
        id == other.id || nameKey == other.nameKey
    }

    /// The same for two copies of one album.
    var nameKey: String { Words.simple(title) + "/" + Words.simple(artist) }

    /// Leaves out "(feat. Someone)" and "[Deluxe]".
    static func withoutExtras(_ title: String) -> String {
        let short = title.prefix { $0 != "(" && $0 != "[" }.trimmingCharacters(in: .whitespaces)
        return short.isEmpty ? title : short
    }
}
