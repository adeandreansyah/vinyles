import SwiftUI

// The smaller parts of search and the artist page.

struct SectionTitle: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .style(.header)
            .accessibilityAddTraits(.isHeader)
            .padding(.horizontal, Spacing.l)
    }
}

/// All, Albums, Artists, Songs.
struct FilterChips: View {
    @Binding var filter: SearchFilter

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: Spacing.s) {
                ForEach(SearchFilter.allCases) { choice in
                    let isOn = choice == filter
                    Button { withAnimation(.easeInOut(duration: 0.2)) { filter = choice } } label: {
                        Text(choice.rawValue)
                            .style(.bodyStrong)
                            .foregroundStyle(isOn ? Color(.systemBackground) : Color.primary)
                            .padding(.horizontal, Spacing.l)
                            .padding(.vertical, Spacing.s)
                            .background(Color.primary.opacity(isOn ? 1 : 0.08), in: .capsule)
                            .frame(minHeight: 44)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }
            .padding(.horizontal, Spacing.l)
        }
        .scrollIndicators(.hidden)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.top, Spacing.s)
        .sensoryFeedback(.selection, trigger: filter)
    }
}

/// A suggestion or a recent search. What you typed is quiet, the rest stands out.
struct WordsRow: View {
    let words: String
    let typed: String
    let symbol: String
    let choose: () -> Void

    var body: some View {
        Button(action: choose) {
            HStack(spacing: Spacing.m) {
                Image(systemName: symbol)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(width: 48) // As wide as the pictures below, so all text lines up.
                    .accessibilityHidden(true)
                label
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .frame(minHeight: 48)
            .padding(.horizontal, Spacing.l)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private var label: Text {
        guard !typed.isEmpty, let match = words.range(of: typed, options: [.caseInsensitive, .diacriticInsensitive]) else {
            return Text(words).style(.bodyStrong)
        }
        return Text(words[..<match.lowerBound]).style(.bodyStrong)
            + Text(words[match]).style(.body).foregroundStyle(.secondary)
            + Text(words[match.upperBound...]).style(.bodyStrong)
    }
}

/// One line in a list of results.
struct HitRow: View {
    let hit: SearchHit
    /// "Album", "Artist" or "Song". Without it, songs show their length.
    let showsKind: Bool
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            HStack(spacing: Spacing.m) {
                HitPicture(hit: hit, side: 48)
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(hit.title).style(.body).lineLimit(1)
                    HitSubtitle(hit: hit)
                }
                Spacer(minLength: Spacing.s)
                if showsKind {
                    Text(hit.kind)
                        .style(.badge)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Color.primary.opacity(0.08), in: .rect(cornerRadius: Radius.small))
                } else if case .song(let song) = hit, song.song.seconds > 0 {
                    Text(Duration.seconds(song.song.seconds).formatted(.time(pattern: .minuteSecond)))
                        .style(.caption)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, Spacing.l)
            .padding(.vertical, Spacing.s)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

/// The artist's name under an album or a song.
struct HitSubtitle: View {
    let hit: SearchHit

    var body: some View {
        HStack(spacing: Spacing.xs) {
            if case .song(let song) = hit, song.song.isExplicit {
                Image(systemName: "e.square.fill")
                    .font(.caption)
                    .accessibilityLabel("Explicit")
            }
            if let text {
                Text(text).style(.caption).lineLimit(1)
            }
        }
        .foregroundStyle(.secondary)
    }

    private var text: String? {
        switch hit {
        case .album(let album): album.artist
        case .artist(let artist): artist.genre
        case .song(let song): song.artist
        }
    }
}

extension SearchHit {
    var kind: String {
        switch self {
        case .album(let album): album.isSingle ? "Single" : "Album"
        case .artist: "Artist"
        case .song: "Song"
        }
    }

    /// The album whose cover and color it uses.
    var album: Album? {
        switch self {
        case .album(let album): album
        case .artist(let artist): artist.album
        case .song(let song): song.album
        }
    }
}

/// A square cover, or a round record for artists.
struct HitPicture: View {
    let hit: SearchHit
    let side: CGFloat

    var body: some View {
        Group {
            if case .artist(let artist) = hit {
                PictureDisc(artist: artist)
            } else if let album = hit.album {
                CoverArt(album: album, showsTitle: false, size: side > 100 ? .regular : .small)
                    .clipShape(.rect(cornerRadius: Radius.small))
            }
        }
        .frame(width: side, height: side)
        .accessibilityHidden(true)
    }
}

/// An artist as a picture disc: a record with a cover printed on it.
struct PictureDisc: View {
    let artist: Artist
    var size = ArtworkStore.Size.small

    var body: some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let album = artist.album {
                    CoverArt(album: album, showsTitle: false, size: size)
                } else {
                    Color.primary.opacity(0.08)
                }
            }
            .clipShape(.circle)
            .overlay {
                GeometryReader { proxy in
                    let hole = proxy.size.width * 0.1
                    ZStack {
                        // Grooves, the edge, and the hole.
                        ForEach(1..<4) { ring in
                            Circle()
                                .inset(by: proxy.size.width * 0.1 * CGFloat(ring))
                                .stroke(.white.opacity(0.16), lineWidth: 0.5)
                        }
                        Circle().strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5)
                        Circle()
                            .fill(Color(.systemBackground))
                            .frame(width: hole, height: hole)
                            .overlay { Circle().strokeBorder(.black.opacity(0.2), lineWidth: 0.5) }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
    }
}

/// The best match, on a card in the color of its cover, like an album's page.
struct TopHit: View {
    let hit: SearchHit
    let open: () -> Void

    var body: some View {
        let colors = hit.album.map(AlbumColors.init(album:))
        Button(action: open) {
            HStack(spacing: Spacing.l) {
                HitPicture(hit: hit, side: 80)
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(hit.title).style(.albumTitle).lineLimit(2)
                    Text(details).style(.body).lineLimit(1)
                        .foregroundStyle(colors?.quietText ?? .secondary)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: isSong ? "play.fill" : "chevron.forward")
                    .font(.subheadline)
                    .frame(width: 40, height: 40)
                    .background(Color.primary.opacity(0.15), in: .circle)
                    .accessibilityHidden(true)
            }
            .padding(Spacing.l)
            .foregroundStyle(Color.primary)
            .background {
                RoundedRectangle(cornerRadius: Radius.medium)
                    .fill(LinearGradient(colors: colors.map { [$0.top, $0.bottom] }
                                         ?? [Color.primary.opacity(0.08), Color.primary.opacity(0.08)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                    .overlay {
                        // A white card needs an edge on a white page.
                        RoundedRectangle(cornerRadius: Radius.medium)
                            .strokeBorder(Color.primary.opacity(colors?.isWhite == true ? 0.12 : 0), lineWidth: 1)
                    }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .modifier(CardScheme(scheme: colors?.scheme))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    private var isSong: Bool {
        if case .song = hit { true } else { false }
    }

    private var details: String {
        switch hit {
        case .artist: hit.kind
        case .album(let album): "\(hit.kind) · \(album.artist)"
        case .song(let song): "\(hit.kind) · \(song.artist)"
        }
    }
}

/// White text on a dark card, and dark text on a white one.
private struct CardScheme: ViewModifier {
    let scheme: ColorScheme?
    @Environment(\.colorScheme) private var current

    func body(content: Content) -> some View {
        content.environment(\.colorScheme, scheme ?? current)
    }
}

/// An album standing on a ledge, with its name below.
struct AlbumCard: View {
    let album: Album
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            VStack(alignment: .leading, spacing: Spacing.m) {
                VStack(spacing: 0) {
                    CoverArt(album: album, showsTitle: false)
                        .shadow(color: .black.opacity(0.15), radius: 4, y: 2)
                    Ledge()
                        .padding(.horizontal, -Spacing.s)
                }
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(album.shortTitle).style(.title).lineLimit(2)
                    Text([album.year, album.artist].compactMap { $0 }.joined(separator: " · "))
                        .style(.caption).lineLimit(1)
                        .foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.leading)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Opens the album")
    }
}

/// Albums side by side. Swipe for more.
struct AlbumRow: View {
    let albums: [Album]
    let open: (Album) -> Void
    @ScaledMetric(relativeTo: .subheadline) private var width: CGFloat = 132

    var body: some View {
        ScrollView(.horizontal) {
            // Not lazy: the tallest card sets the height, so no cover has to shrink.
            HStack(alignment: .top, spacing: Spacing.xl) {
                ForEach(albums) { album in
                    AlbumCard(album: album) { open(album) }
                        .frame(width: min(width, 220))
                }
            }
            .padding(.horizontal, Spacing.l + Spacing.s)
            .padding(.vertical, Spacing.xs) // Room for the shadows.
        }
        .scrollIndicators(.hidden)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// Two next to each other, or one when the text is very large.
private struct PairGrid<Content: View>: View {
    @ViewBuilder let content: () -> Content
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Spacing.xxl, alignment: .top),
                                 count: textSize.isAccessibilitySize ? 1 : 2),
                  spacing: Spacing.xl, content: content)
            .padding(.horizontal, Spacing.xl)
    }
}

struct AlbumGrid: View {
    let albums: [Album]
    let open: (Album) -> Void

    var body: some View {
        PairGrid {
            ForEach(albums) { album in
                AlbumCard(album: album) { open(album) }
            }
        }
    }
}

struct ArtistGrid: View {
    let artists: [Artist]
    let open: (Artist) -> Void

    var body: some View {
        PairGrid {
            ForEach(artists) { artist in
                Button { open(artist) } label: {
                    VStack(spacing: Spacing.m) {
                        PictureDisc(artist: artist, size: .regular)
                            .shadow(color: .black.opacity(0.15), radius: 4, y: 2)
                        VStack(spacing: Spacing.xs) {
                            Text(artist.name).style(.title).lineLimit(2)
                            Text(artist.genre ?? "Artist").style(.caption).foregroundStyle(.secondary)
                        }
                        .multilineTextAlignment(.center)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isButton)
            }
        }
    }
}
