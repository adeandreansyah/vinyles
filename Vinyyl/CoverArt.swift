import SwiftUI

/// A square album cover: the real one from Apple Music, or an image from
/// Assets for made-up albums. Draws a stand-in if there is neither.
struct CoverArt: View {
    let album: Album
    var showsTitle = true
    var size = ArtworkStore.Size.regular

    var body: some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    standIn
                }
            }
            .clipped()
            .task(id: album.id) { await ArtworkStore.load(album, size: size) }
    }

    private var image: UIImage? {
        album.libraryID == nil ? UIImage(named: album.coverImageName) : ArtworkStore.artwork(for: album).image
    }

    private var problem: String? {
        album.libraryID == nil ? nil : ArtworkStore.artwork(for: album).problem
    }

    private var standIn: some View {
        LinearGradient(colors: album.colors, startPoint: .topLeading, endPoint: .bottomTrailing)
            .overlay {
                GeometryReader { proxy in
                    Circle()
                        .fill(.white.opacity(0.12))
                        .frame(width: proxy.size.width * 0.9)
                        .position(x: proxy.size.width * 0.8, y: proxy.size.height * 0.25)
                }
            }
            .overlay(alignment: .bottomLeading) {
                if showsTitle {
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Text(album.title).style(.title).lineLimit(3)
                        Text(album.artist).style(.caption).lineLimit(1)
                        if Demo.explainsMissingCovers, let problem {
                            Text(problem).style(.caption)
                        }
                    }
                    .minimumScaleFactor(0.5)
                    .multilineTextAlignment(.leading)
                    .foregroundStyle(.white)
                    .padding(Spacing.m)
                }
            }
    }
}
