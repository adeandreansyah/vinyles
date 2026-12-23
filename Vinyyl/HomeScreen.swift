import SwiftUI

/// The main screen, from top to bottom:
/// header, albums, record and player, shelves, and the floating bar.
struct HomeScreen: View {
    @State private var album = SampleData.albums[0]
    @State private var isPlaying = false

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                VStack(spacing: Spacing.xl) {
                    HomeHeader()
                    AlbumPager(pages: SampleData.pages, selection: $album)
                }
                .padding(.bottom, Spacing.xxl)
                .background { BackgroundRings() }
                .zIndex(2) // Keeps the record's glow behind the albums.

                Turntable(album: album, isPlaying: $isPlaying)

                ShelfSheet(shelves: SampleData.shelves)
                    .zIndex(1)
            }
        }
        .scrollIndicators(.hidden)
        .background(Color(.systemBackground))
        .safeAreaInset(edge: .bottom) { BottomBar() }
    }
}

private struct HomeHeader: View {
    var body: some View {
        HStack {
            Text("Vinyyl")
                .style(.header)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            // Not connected yet.
            Button {} label: {
                Image(systemName: "square.grid.2x2")
                    .font(.subheadline)
                    .frame(width: 44, height: 44)
                    .contentShape(.circle)
            }
            .buttonStyle(.plain)
            .glassBackground(in: Circle())
            .accessibilityLabel("Change layout")
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        }
        .padding(.horizontal, Spacing.xl)
        .padding(.top, Spacing.s)
    }
}

/// The faint record-groove lines behind the albums.
private struct BackgroundRings: View {
    var body: some View {
        ZStack {
            ForEach(0..<6) { ring in
                Capsule()
                    .inset(by: CGFloat(ring) * Spacing.xl)
                    .stroke(Color.primary.opacity(0.05), lineWidth: 1)
            }
        }
        .accessibilityHidden(true)
    }
}

#Preview("Light") {
    HomeScreen()
}

#Preview("Dark") {
    HomeScreen()
        .preferredColorScheme(.dark)
}

#Preview("Largest text") {
    HomeScreen()
        .environment(\.dynamicTypeSize, .accessibility5)
}
