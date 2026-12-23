import SwiftUI

/// A square album cover. Uses your image from Assets if there is one,
/// and otherwise draws a stand-in.
struct CoverArt: View {
    let album: Album
    var showsTitle = true

    var body: some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let image = UIImage(named: album.coverImageName) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    standIn
                }
            }
            .clipped()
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
                    }
                    .minimumScaleFactor(0.5)
                    .multilineTextAlignment(.leading)
                    .foregroundStyle(.white)
                    .padding(Spacing.m)
                }
            }
    }
}
