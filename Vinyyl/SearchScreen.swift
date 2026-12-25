import SwiftUI

/// Search: suggestions while you type, then the results. The field itself is
/// in the bar at the bottom.
struct SearchScreen: View {
    @Bindable var search: SearchModel
    let open: (SearchHit) -> Void

    var body: some View {
        VStack(spacing: 0) {
            if search.showsResults {
                FilterChips(filter: $search.filter)
            }
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Color(.systemBackground))
        .task(id: search.question) { await search.search() }
    }

    @ViewBuilder
    private var content: some View {
        if search.query.isEmpty {
            start
        } else if search.showsResults {
            if hasResults { results } else { nothing }
        } else {
            suggestions
        }
    }

    private func list(@ViewBuilder _ rows: () -> some View) -> some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0, content: rows)
                .padding(.vertical, Spacing.l)
        }
        .scrollDismissesKeyboard(.immediately)
        // Leaves room for the bar.
        .contentMargins(.bottom, DrawerGeometry.barHeight, for: .scrollContent)
    }

    // MARK: Before typing

    @ViewBuilder
    private var start: some View {
        if search.recent.isEmpty {
            ContentUnavailableView("Find your next record", systemImage: "opticaldisc",
                                   description: Text("Search your library and all of Apple Music."))
        } else {
            list {
                HStack {
                    SectionTitle("Recent searches")
                    Spacer()
                    Button("Clear") { withAnimation { search.forgetRecent() } }
                        .font(TextStyle.body.font)
                        .foregroundStyle(.secondary)
                        .frame(minHeight: 44)
                }
                .padding(.trailing, Spacing.l)
                ForEach(search.recent, id: \.self) { words in
                    WordsRow(words: words, typed: "", symbol: "clock") { search.submit(words) }
                }
            }
        }
    }

    // MARK: While typing

    private var suggestions: some View {
        list {
            ForEach(search.suggestions, id: \.self) { words in
                WordsRow(words: words, typed: search.query, symbol: "magnifyingglass") { search.submit(words) }
            }
            // The best matches, to open right away.
            ForEach(quickHits) { hit in
                HitRow(hit: hit, showsKind: true) { open(hit) }
            }
            if case .problem(let text) = search.status { problem(text) }
        }
    }

    private var quickHits: [SearchHit] {
        Array((search.results.top.map { [$0] } ?? []) + search.results.mixed.prefix(3))
    }

    // MARK: Results

    private var hasResults: Bool {
        switch search.filter {
        case .all: !search.results.isEmpty
        case .albums: !search.results.albums.isEmpty
        case .artists: !search.results.artists.isEmpty
        case .songs: !search.results.songs.isEmpty
        }
    }

    private var results: some View {
        list {
            switch search.filter {
            case .all: everything
            case .albums:
                AlbumGrid(albums: search.results.albums) { open(.album($0)) }
            case .artists:
                ArtistGrid(artists: search.results.artists) { open(.artist($0)) }
            case .songs:
                ForEach(search.results.songs) { song in
                    HitRow(hit: .song(song), showsKind: false) { open(.song(song)) }
                }
            }
            if case .problem(let text) = search.status { problem(text) }
        }
        // Another filter starts at the top again.
        .id(search.filter)
    }

    @ViewBuilder
    private var everything: some View {
        if let top = search.results.top {
            TopHit(hit: top) { open(top) }
                .padding(.horizontal, Spacing.l)
                .padding(.bottom, Spacing.xl)
        }
        let row = rowAlbums
        if row.count > 1 {
            SectionTitle(rowTitle)
                .padding(.bottom, Spacing.m)
            AlbumRow(albums: row) { open(.album($0)) }
                .padding(.bottom, Spacing.l)
        }
        ForEach(search.results.mixed) { hit in
            HitRow(hit: hit, showsKind: true) { open(hit) }
        }
    }

    /// The best artist's albums if there are some, or else all albums.
    private var rowAlbums: [Album] {
        let albums = search.results.albums
        guard case .artist(let artist) = search.results.top else { return Array(albums.prefix(10)) }
        let own = albums.filter { Words.simple($0.artist) == artist.id }
        return Array((own.count > 1 ? own : albums).prefix(10))
    }

    private var rowTitle: String {
        guard case .artist(let artist) = search.results.top,
              rowAlbums.allSatisfy({ Words.simple($0.artist) == artist.id }) else { return "Albums" }
        return "Albums by \(artist.name)"
    }

    @ViewBuilder
    private var nothing: some View {
        switch search.status {
        case .searching:
            ProgressView()
        case .problem(let text):
            ContentUnavailableView {
                Label("No results yet", systemImage: "wifi.exclamationmark")
            } description: {
                Text(text)
            } actions: {
                Button("Try Again") { Task { await search.search() } }
            }
        case .ready:
            ContentUnavailableView.search(text: search.query)
        }
    }

    private func problem(_ text: String) -> some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Text(text).style(.body).foregroundStyle(.secondary)
            Button("Try Again") { Task { await search.search() } }
                .font(TextStyle.bodyStrong.font)
        }
        .padding(Spacing.l)
    }
}

#Preview {
    @Previewable @State var search = SearchModel(library: MusicLibrary(usesSamples: true))
    SearchScreen(search: search) { _ in }
        .onAppear { search.submit("olivia") }
}
