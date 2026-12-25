import SwiftUI

// The smaller parts of the album page.

/// Title, artist, sound quality and ratings.
struct AlbumInfo: View {
    let album: Album

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.l) {
            VStack(alignment: .leading, spacing: Spacing.s) {
                Text(album.title)
                    .style(.albumTitle)
                    .accessibilityAddTraits(.isHeader)
                Text(album.artist).style(.body)
                HStack(spacing: Spacing.s) {
                    if let genre = album.genre {
                        Text(genre).style(.badge)
                    }
                    if album.genre != nil, album.year != nil { Dot() }
                    if let year = album.year {
                        Text(year).style(.badge)
                    }
                    if album.extras != nil { soundQuality }
                }
                .accessibilityElement(children: .combine)
            }
            ratings
        }
        // The logos can't grow, so the text beside them stops growing too.
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }

    @ViewBuilder
    private var soundQuality: some View {
        Dot()
        Image("dolby-atmos")
            .accessibilityLabel("Dolby Atmos")
        Dot()
        HStack(spacing: 1) {
            Image("lossless-mark")
                .accessibilityHidden(true)
            Image("lossless")
                .accessibilityLabel("Lossless")
        }
    }

    private var ratings: some View {
        HStack(spacing: Spacing.xs) {
            Image("award")
                .accessibilityHidden(true)
            Text("\(album.madeUpRating.score)").style(.badge)
            Dot()
                .padding(.horizontal, Spacing.xs)
            Text("\(album.madeUpRating.count.formatted()) Ratings").style(.badge)
        }
        .padding(.horizontal, Spacing.s)
        .padding(.vertical, 6)
        .background(Color.primary.opacity(0.15), in: .rect(cornerRadius: Radius.small))
        .accessibilityElement(children: .combine)
    }
}

/// The text about the album. Tap it to read all of it.
struct AlbumAbout: View {
    let text: String
    /// Where the text comes from, if it isn't Vinyyl's own.
    let source: URL?
    let shortLength: Int
    @State private var isOpen = false

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Button {
                withAnimation { isOpen.toggle() }
            } label: {
                Text(text)
                    .style(.body)
                    .lineSpacing(2)
                    .lineLimit(isOpen ? nil : shortLength)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityHint(isOpen ? "Shows less" : "Shows all of the text")
            if let source {
                // Wikipedia's license asks for this line.
                Link("From Wikipedia, CC BY-SA", destination: source)
                    .font(.caption)
                    .underline()
            }
        }
    }
}

/// The small dot between details.
private struct Dot: View {
    var body: some View {
        Circle()
            .frame(width: 3, height: 3)
            .accessibilityHidden(true)
    }
}

/// A thin line.
struct Separator: View {
    var body: some View {
        Rectangle()
            .fill(Color.primary.opacity(0.12))
            .frame(height: 1)
    }
}

/// Play, Rate and Add. Only Play works for now.
struct AlbumButtons: View {
    /// The color of the text on the Play button.
    let color: Color
    let isPlaying: Bool
    let play: () -> Void

    var body: some View {
        HStack(spacing: Spacing.s) {
            Button(action: play) {
                HStack(spacing: Spacing.s) {
                    Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                    Text(isPlaying ? "Pause" : "Play").style(.button)
                }
                .foregroundStyle(color)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(Color.primary, in: .capsule)
                .contentShape(.capsule)
            }
            .accessibilityLabel(isPlaying ? "Pause album" : "Play album")

            Button {} label: {
                Text("Rate")
                    .style(.button)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .background(Color.primary.opacity(0.12), in: .capsule)
                    .contentShape(.capsule)
            }

            Button {} label: {
                Image(systemName: "plus")
                    .font(.title3)
                    .frame(width: 48, height: 48)
                    .background(Color.primary.opacity(0.12), in: .circle)
                    .contentShape(.circle)
            }
            .accessibilityLabel("Add to a shelf")
        }
        .buttonStyle(.plain)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}

/// One song in the list.
struct SongRow: View {
    let song: Song
    let isCurrent: Bool
    let quietText: Color
    let play: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            Button(action: play) {
                HStack(alignment: .firstTextBaseline, spacing: Spacing.l) {
                    number
                        .foregroundStyle(quietText)
                        .frame(minWidth: 25)
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        HStack(spacing: Spacing.xs) {
                            Text(song.title).style(.body)
                            if song.isExplicit {
                                Image(systemName: "e.square.fill")
                                    .font(.subheadline)
                                    .foregroundStyle(quietText)
                                    .accessibilityLabel("Explicit")
                            }
                        }
                        if let guest = song.guest {
                            Text(guest).style(.body).foregroundStyle(quietText)
                        }
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 51, alignment: .leading)
                .padding(.vertical, song.guest == nil ? 0 : Spacing.s)
                .contentShape(.rect)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(isCurrent ? .isSelected : [])

            // Not connected yet.
            Button {} label: {
                Image(systemName: "ellipsis")
                    .foregroundStyle(quietText)
                    .frame(width: 44, height: 44)
                    .contentShape(.rect)
            }
            .accessibilityLabel("More for \(song.title)")
        }
        .buttonStyle(.plain)
        .padding(.leading, Spacing.l)
        .padding(.trailing, Spacing.xs)
        .overlay(alignment: .top) {
            if song.id > 1 {
                Separator()
                    .padding(.leading, 57) // Lines up with the song titles.
            }
        }
    }

    /// The song's number, or a small wave for the one on the turntable.
    @ViewBuilder
    private var number: some View {
        if isCurrent {
            Image(systemName: "waveform").font(.subheadline)
        } else {
            Text("\(song.id)").style(.bodyStrong)
        }
    }
}

/// Release date, length and copyright.
struct ReleaseDetails: View {
    let album: Album

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            if album.extras != nil {
                HStack(spacing: Spacing.s) {
                    Image("apple-digital-master")
                        .accessibilityHidden(true)
                    Text("Apple Digital Master").style(.body)
                }
            }
            VStack(alignment: .leading, spacing: Spacing.xs) {
                if let releaseDate = album.releaseDate {
                    Text(releaseDate).style(.body)
                }
                if !album.songs.isEmpty {
                    Text("\(album.songs.count) \(album.songs.count == 1 ? "song" : "songs"), \(length)").style(.body)
                }
                if album.extras != nil, let year = album.year {
                    HStack(spacing: Spacing.xs) {
                        Image(systemName: "p.circle")
                            .font(.caption)
                            .accessibilityHidden(true)
                        Text("\(year) \(album.artist)").style(.body)
                    }
                }
            }
        }
    }

    private var length: String {
        let seconds = album.songs.reduce(0) { $0 + $1.seconds }
        return Duration.seconds(seconds)
            .formatted(.units(allowed: [.hours, .minutes], width: .wide))
    }
}
