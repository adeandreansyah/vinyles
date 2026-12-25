import UIKit

/// Finds covers in Apple's public music catalogue. Used when the iPhone has no
/// cover itself, which happens with albums that are streamed, not downloaded.
/// Only the album's catalogue number, or its title and artist, is sent to Apple.
actor OnlineCovers {
    static let shared = OnlineCovers()

    /// The library's albums, so many can be looked up at once.
    private var albums: [Album] = []
    private var lookup: Task<[UInt64: String], Never>?
    /// Where each cover is, by the album's library number. Kept between launches.
    private var addresses: [String: String]
    /// Albums Apple does not know, so they are only searched for once.
    private var unknown: [UInt64: Problem] = [:]
    private static let savedKey = "coverAddresses"

    /// When the last searches were. Apple allows about 20 a minute.
    private var searches: [Date] = []

    init() {
        addresses = UserDefaults.standard.dictionary(forKey: Self.savedKey) as? [String: String] ?? [:]
    }

    /// Gets ready for these albums. Nothing is sent until a cover is needed.
    func use(_ albums: [Album]) {
        self.albums = albums
        lookup = nil
    }

    /// The cover, or the reason why there is none.
    func cover(for album: Album, side: Int) async -> CoverResult {
        if let address = album.coverAddress { return await Self.picture(at: address, side: side) }
        guard let id = album.libraryID else { return .missing("no library number") }
        switch await self.address(for: album, id: id) {
        case .success(let address): return await Self.picture(at: address, side: side)
        case .failure(let problem): return .missing(problem.text)
        }
    }

    private static func picture(at address: String, side: Int) async -> CoverResult {
        // The address ends in the size, such as "100x100bb.jpg".
        let sized = address.replacingOccurrences(of: "100x100", with: "\(side)x\(side)")
        guard let url = URL(string: sized) else { return .missing("bad address") }
        switch await data(from: url) {
        case .success(let data):
            guard let image = UIImage(data: data) else { return .missing("unreadable picture") }
            return .found(image)
        case .failure(let problem):
            return .missing("picture " + problem.text)
        }
    }

    private func address(for album: Album, id: UInt64) async -> Swift.Result<String, Problem> {
        if let known = addresses["\(id)"] { return .success(known) }
        if let problem = unknown[id] { return .failure(problem) }
        if lookup == nil {
            let albums = albums
            lookup = Task { await Self.lookUp(albums) }
        }
        if let found = await lookup?.value[id] {
            save(found, for: id)
            return .success(found)
        }
        let result = await search(for: album)
        switch result {
        case .success(let found): save(found, for: id)
        case .failure(let problem): if problem.isFinal { unknown[id] = problem }
        }
        return result
    }

    private func save(_ address: String, for id: UInt64) {
        guard addresses["\(id)"] != address else { return }
        addresses["\(id)"] = address
        UserDefaults.standard.set(addresses, forKey: Self.savedKey)
    }

    // MARK: By catalogue number

    /// Apple refuses a whole group if one number in it looks odd, so odd ones
    /// are left out. Songs you added yourself can have those.
    static func isCatalogueNumber(_ text: String) -> Bool {
        guard let number = Int(text) else { return false }
        return number > 0 && number < 100_000_000_000
    }

    private static func lookUp(_ albums: [Album]) async -> [UInt64: String] {
        var missing: [String: UInt64] = [:]
        for album in albums {
            if let number = album.storeID, let id = album.libraryID, isCatalogueNumber(number) {
                missing[number] = id
            }
        }
        var found: [UInt64: String] = [:]
        // Your own country first. Some albums are only in another one.
        for country in countries {
            let numbers = missing.keys.sorted()
            for start in stride(from: 0, to: numbers.count, by: 50) {
                let group = Array(numbers[start..<min(start + 50, numbers.count)])
                for match in await lookUp(group, in: country) {
                    guard let number = match.trackId.map(String.init), let id = missing[number],
                          let address = match.artworkUrl100 else { continue }
                    found[id] = address
                    missing[number] = nil
                }
            }
        }
        return found
    }

    /// If Apple still refuses a group, tries each half, so one bad number can't spoil the rest.
    private static func lookUp(_ numbers: [String], in country: String) async -> [Match] {
        switch await matches(from: "lookup", ["id": numbers.joined(separator: ","), "country": country]) {
        case .success(let matches):
            return matches
        case .failure(let problem):
            guard problem.isRefusal, numbers.count > 1 else { return [] }
            let middle = numbers.count / 2
            let first = await lookUp(Array(numbers[..<middle]), in: country)
            return first + (await lookUp(Array(numbers[middle...]), in: country))
        }
    }

    /// Where to look: your own country, then the US.
    static var countries: [String] {
        // Some iPhones are set to a region like "001", the whole world. Apple refuses those.
        guard let own = Locale.current.region?.identifier, own != "US",
              own.count == 2, own.allSatisfy(\.isLetter) else { return ["US"] }
        return [own, "US"]
    }

    // MARK: By name

    private func search(for album: Album) async -> Swift.Result<String, Problem> {
        // Apple's search does better with "BULLY" than with "BULLY - DELUXE".
        let shortTitle = album.title.split(separator: #/\s[-–(\[]/#).first.map(String.init) ?? album.title
        var problem = Problem(text: "not found")
        for (country, title) in Self.countries.map({ ($0, album.title) }) + [("US", shortTitle)] {
            await waitForTurn()
            let question = ["term": "\(album.artist) \(title)", "entity": "album", "limit": "25", "country": country]
            switch await Self.matches(from: "search", question) {
            case .failure(let failure):
                problem = Problem(text: "search " + failure.text)
            case .success(let matches):
                if let address = Self.bestMatch(for: album, in: matches)?.artworkUrl100 { return .success(address) }
                problem = Problem(text: "not found, number \(album.storeID ?? "none")", isFinal: true)
            }
        }
        return .failure(problem)
    }

    /// Better no cover than the wrong one, so title and artist must both fit.
    private static func bestMatch(for album: Album, in matches: [Match]) -> Match? {
        let title = simple(album.title), artist = simple(album.artist)
        let sameArtist = matches.filter { match in
            let other = simple(match.artistName ?? "")
            return !other.isEmpty && (other.contains(artist) || artist.contains(other))
        }
        return sameArtist.first { simple($0.collectionName ?? "") == title }
            ?? sameArtist.first { match in
                let other = simple(match.collectionName ?? "")
                return !other.isEmpty && (other.hasPrefix(title) || title.hasPrefix(other))
            }
    }

    /// Lets 15 searches through each minute. The rest wait.
    private func waitForTurn() async {
        while true {
            searches.removeAll { $0.timeIntervalSinceNow < -60 }
            guard searches.count >= 15, let oldest = searches.first else { break }
            try? await Task.sleep(for: .seconds(max(60 + oldest.timeIntervalSinceNow, 0.5)))
        }
        searches.append(.now)
    }

    /// Only letters and numbers, so "BULLY - DELUXE" matches "Bully (Deluxe)".
    private static func simple(_ text: String) -> String {
        text.lowercased().filter { $0.isLetter || $0.isNumber }
    }

    // MARK: Asking Apple

    private struct Problem: Error {
        let text: String
        var isRefusal = false
        /// True if asking again won't help.
        var isFinal = false
    }

    private struct Answer: Decodable {
        let results: [Match]
    }

    private struct Match: Decodable {
        let trackId: Int?
        let collectionName: String?
        let artistName: String?
        let artworkUrl100: String?
    }

    private static func matches(from service: String,
                                _ question: [String: String]) async -> Swift.Result<[Match], Problem> {
        var parts = URLComponents(string: "https://itunes.apple.com/\(service)")
        parts?.queryItems = question.map { URLQueryItem(name: $0.key, value: $0.value) }
        guard let url = parts?.url else { return .failure(Problem(text: "bad address")) }
        return await data(from: url).flatMap { data in
            guard let answer = try? JSONDecoder().decode(Answer.self, from: data) else {
                return .failure(Problem(text: "unreadable answer"))
            }
            return .success(answer.results)
        }
    }

    private static func data(from url: URL) async -> Swift.Result<Data, Problem> {
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard status == 200 else { return .failure(Problem(text: "error \(status)", isRefusal: status == 400)) }
            return .success(data)
        } catch {
            return .failure(Problem(text: "error \((error as NSError).code)"))
        }
    }
}

enum CoverResult {
    case found(UIImage)
    /// Why there is no cover, in a few words.
    case missing(String)
}
