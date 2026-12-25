import SwiftUI

/// What you type in the search field, and what it finds.
@MainActor
@Observable
final class SearchModel {
    enum Status {
        case ready
        /// Apple's catalogue hasn't answered yet.
        case searching
        case problem(String)
    }

    /// True while search covers the main screen.
    private(set) var isOpen = false
    /// Set when the keyboard should come up by itself.
    var wantsKeyboard = false
    var text = "" {
        didSet {
            guard text != oldValue else { return }
            // Typing again goes back from the results to the suggestions.
            if text != submitted { submitted = nil }
        }
    }
    var filter = SearchFilter.all
    private(set) var submitted: String?
    private(set) var results = SearchResults()
    private(set) var suggestions: [String] = []
    private(set) var status = Status.ready

    private let library: MusicLibrary

    init(library: MusicLibrary) {
        self.library = library
    }

    var query: String { text.trimmingCharacters(in: .whitespaces) }
    var showsResults: Bool { submitted != nil && !query.isEmpty }

    /// Changes when there is something new to look for.
    var question: Question { Question(query: query, isFull: showsResults) }

    struct Question: Hashable {
        let query: String
        /// The full list, or only enough for suggestions.
        let isFull: Bool
    }

    /// Goes up each time the keyboard should go away.
    private(set) var timesQuiet = 0
    func hideKeyboard() { timesQuiet += 1 }

    func open() {
        isOpen = true
        wantsKeyboard = true
    }

    func close() {
        isOpen = false
        text = ""
    }

    /// Shows the full results.
    func submit(_ words: String? = nil) {
        if let words { text = words }
        guard !query.isEmpty else { return }
        filter = .all
        submitted = text
        hideKeyboard()
        remember(query)
    }

    /// Looks in your library right away, then in Apple's catalogue.
    func search() async {
        let question = question, query = question.query
        guard !query.isEmpty else {
            results = SearchResults()
            suggestions = []
            status = .ready
            return
        }
        status = .searching
        let own = await library.matches(for: query)
        guard !Task.isCancelled else { return }
        // Keeps the last results on screen while you type on, so nothing blinks.
        if results.fits(query) {
            suggestions = suggestions.filter(Words(query).match)
        } else {
            show(own, CatalogueMatches(), for: query)
        }

        // Waits for a short pause in your typing, so Apple isn't asked about every letter.
        if !question.isFull {
            guard query.count > 1, (try? await Task.sleep(for: .seconds(0.35))) != nil else {
                if !Task.isCancelled { status = .ready }
                return
            }
        }
        do {
            var found = try await Catalogue.shared.quickSearch(query)
            guard !Task.isCancelled else { return }
            show(own, found, for: query)
            if question.isFull {
                found.albums = try await Catalogue.shared.albums(query)
                guard !Task.isCancelled else { return }
                show(own, found, for: query)
                status = .ready
                await addArtistCovers()
            }
            status = .ready
        } catch {
            guard !Task.isCancelled else { return }
            show(own, CatalogueMatches(), for: query)
            status = .problem((error as? Catalogue.Problem) == .busy
                ? "Apple Music is busy. Wait a few seconds, then try again."
                : "Apple Music can't be reached. Check your internet connection.")
        }
    }

    private func show(_ own: LibraryMatches, _ found: CatalogueMatches, for query: String) {
        results = SearchResults(query: query, library: own, catalogue: found)
        suggestions = results.suggestions(for: query)
    }

    /// Finds a cover for artists who have none yet.
    private func addArtistCovers() async {
        let missing = results.artists.prefix(20).filter { $0.album == nil }.compactMap(\.catalogueID)
        guard let covers = try? await Catalogue.shared.firstAlbums(ofArtists: missing), !Task.isCancelled else { return }
        for index in results.artists.indices {
            guard results.artists[index].album == nil, let id = results.artists[index].catalogueID else { continue }
            results.artists[index].album = covers[id]
        }
        if case .artist(let artist) = results.top, let same = results.artists.first(where: { $0.id == artist.id }) {
            results.top = .artist(same)
        }
    }

    // MARK: Recent searches

    private(set) var recent = UserDefaults.standard.stringArray(forKey: "recentSearches") ?? []

    private func remember(_ words: String) {
        recent.removeAll { Words.simple($0) == Words.simple(words) }
        recent = Array(([words] + recent).prefix(8))
        UserDefaults.standard.set(recent, forKey: "recentSearches")
    }

    func forgetRecent() {
        recent = []
        UserDefaults.standard.removeObject(forKey: "recentSearches")
    }
}

private extension SearchResults {
    func fits(_ query: String) -> Bool { top.map { Words(query).match($0.title) } ?? false }
}
