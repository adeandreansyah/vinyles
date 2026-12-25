import SwiftUI

/// An artist's page: their picture disc and everything they released.
struct ArtistScreen: View {
    let artist: Artist
    let library: MusicLibrary
    let open: (Album) -> Void

    @State private var albums: [Album] = []
    @State private var status = SearchModel.Status.searching
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Spacing.xl) {
                header
                section("Albums", albums.filter { !$0.isShort })
                section("Singles & EPs", albums.filter(\.isShort))
                switch status {
                case .ready: EmptyView()
                case .searching: ProgressView().frame(maxWidth: .infinity)
                case .problem(let text):
                    VStack(spacing: Spacing.s) {
                        Text(text).style(.body).foregroundStyle(.secondary)
                        Button("Try Again") { Task { await load() } }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.bottom, Spacing.xl)
        }
        .background(Color(.systemBackground))
        .toolbar {
            if !SystemLook.hasRoundTopButtons {
                ToolbarItem(placement: .topBarLeading) {
                    Button { dismiss() } label: { TopButtonIcon(symbol: "chevron.backward") }
                        .accessibilityLabel("Back")
                }
            }
        }
        .navigationBarBackButtonHidden(!SystemLook.hasRoundTopButtons)
        .toolbarRole(.editor)
        .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
        .background {
            if !SystemLook.hasRoundTopButtons { OlderNavigationHelp(canSwipeBack: true) }
        }
        .tint(.primary)
        .task { if albums.isEmpty { await load() } }
    }

    private var header: some View {
        VStack(spacing: Spacing.m) {
            PictureDisc(artist: artist, size: .regular)
                .containerRelativeFrame(.horizontal) { width, _ in width * 0.5 }
                .shadow(color: .black.opacity(0.2), radius: 12, y: 4)
                .accessibilityHidden(true)
            VStack(spacing: Spacing.xs) {
                Text(artist.name).style(.albumTitle)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                if let genre = artist.genre {
                    Text(genre).style(.body).foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, Spacing.l)
    }

    @ViewBuilder
    private func section(_ title: String, _ albums: [Album]) -> some View {
        if !albums.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.l) {
                SectionTitle(title)
                AlbumGrid(albums: albums, open: open)
            }
        }
    }

    private func load() async {
        // Yours first, then everything else, newest first.
        let own = library.albums.filter { Words.simple($0.artist) == artist.id }
        albums = own
        guard let id = artist.catalogueID else { return status = .ready }
        status = .searching
        do {
            albums = SearchResults.merge(library: own, catalogue: try await Catalogue.shared.albums(byArtist: id))
            status = .ready
        } catch is CancellationError {
        } catch {
            status = .problem("The albums didn't load. Check your internet connection.")
        }
    }
}
