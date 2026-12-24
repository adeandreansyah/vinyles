import Foundation

/// A short text about an album, and the page it comes from.
struct AlbumStory: Equatable {
    let text: String
    let page: URL
}

/// Finds texts about albums on Wikipedia, which is free to use as long as the
/// app says where the text comes from. Only the title and artist are sent.
actor AlbumStories {
    static let shared = AlbumStories()

    /// An empty value means that there is no page.
    private var known: [Int: AlbumStory?] = [:]

    func story(for album: Album) async -> AlbumStory? {
        if let answer = known[album.id] { return answer }
        guard let pages = await Self.pages(for: album) else { return nil } // No internet. Try again later.
        let story = Self.bestPage(for: album, in: pages).flatMap(Self.story)
        known[album.id] = .some(story)
        return story
    }

    private struct Answer: Decodable {
        struct Query: Decodable { let pages: [Page]? }
        let query: Query?
    }

    private struct Page: Decodable {
        let title: String
        let index: Int?
        let extract: String?
        /// Such as "2016 studio album by Kanye West".
        let description: String?
        let fullurl: String?
    }

    private static func pages(for album: Album) async -> [Page]? {
        var parts = URLComponents(string: "https://en.wikipedia.org/w/api.php")
        let question = [
            "action": "query", "format": "json", "formatversion": "2",
            "generator": "search", "gsrsearch": "\(shortTitle(album.title)) \(album.artist) album", "gsrlimit": "8",
            "prop": "extracts|description|info", "exintro": "1", "explaintext": "1", "exlimit": "8", "inprop": "url",
        ]
        parts?.queryItems = question.map { URLQueryItem(name: $0.key, value: $0.value) }
        guard let url = parts?.url else { return nil }
        var request = URLRequest(url: url)
        // Wikipedia asks apps to say who they are.
        request.setValue("Vinyyl/1.0 (iOS music app)", forHTTPHeaderField: "User-Agent")
        for _ in 0..<2 {
            guard let (data, response) = try? await URLSession.shared.data(for: request),
                  let reply = response as? HTTPURLResponse else { return nil }
            if reply.statusCode == 200 {
                guard let answer = try? JSONDecoder().decode(Answer.self, from: data) else { return nil }
                return (answer.query?.pages ?? []).sorted { ($0.index ?? 99) < ($1.index ?? 99) }
            }
            // When Wikipedia is busy, it says how many seconds to wait. Then ask once more.
            guard let text = reply.value(forHTTPHeaderField: "Retry-After"), let wait = Int(text), wait <= 60,
                  (try? await Task.sleep(for: .seconds(wait + 1))) != nil else { return nil }
        }
        return nil
    }

    /// Better no text than one about something else, so the page must have the
    /// album's title, be about a record, and name the artist.
    private static func bestPage(for album: Album, in pages: [Page]) -> Page? {
        let title = simple(shortTitle(album.title)), artist = simple(album.artist)
        return pages.first { page in
            let kind = (page.description ?? "").lowercased()
            let isRecord = ["album", "extended play", "ep by", "mixtape", "single", "soundtrack", "song"]
                .contains { kind.contains($0) }
            let start = simple(kind + String((page.extract ?? "").prefix(500)))
            return isRecord && simple(shortTitle(page.title)) == title && start.contains(artist)
        }
    }

    private static func story(_ page: Page) -> AlbumStory? {
        guard let extract = page.extract, let address = page.fullurl, let url = URL(string: address) else { return nil }
        // The first paragraph says the most.
        let first = extract.split(separator: "\n").first.map(String.init) ?? ""
        return first.isEmpty ? nil : AlbumStory(text: first, page: url)
    }

    /// Without endings such as "(Deluxe)" and "- Single".
    private static func shortTitle(_ title: String) -> String {
        title.split(separator: #/\s+[-–]\s+|\s*[(\[]/#).first.map(String.init) ?? title
    }

    private static func simple(_ text: String) -> String {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
            .filter { $0.isLetter || $0.isNumber }
    }
}
