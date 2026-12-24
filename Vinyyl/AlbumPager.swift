import SwiftUI

/// Albums on small ledges, four to a page. Swipe sideways for more.
struct AlbumPager: View {
    let pages: [[Album]]
    @Binding var currentPage: Int?
    /// Both are false for a moment while records are on their way.
    let showsCovers: Bool
    let showsLedges: Bool
    let choose: (Album) -> Void

    private let columns = [
        GridItem(.flexible(), spacing: Spacing.xxl),
        GridItem(.flexible(), spacing: Spacing.xxl),
    ]

    var body: some View {
        VStack(spacing: Spacing.xl) {
            ScrollView(.horizontal) {
                // Lazy, so a big library does not load every cover at once.
                LazyHStack(alignment: .top, spacing: 0) {
                    ForEach(pages.indices, id: \.self) { index in
                        LazyVGrid(columns: columns, spacing: Spacing.xl) {
                            ForEach(pages[index]) { album in
                                albumButton(album)
                            }
                        }
                        // `ShelfGeometry.wallPose` counts on these spacings.
                        .padding(.horizontal, Spacing.xl)
                        .containerRelativeFrame(.horizontal)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $currentPage)
            .scrollIndicators(.hidden)
            .scrollClipDisabled()

            pageDots
                .opacity(showsLedges ? 1 : 0)
                .animation(.easeInOut(duration: 0.3), value: showsLedges)
        }
    }

    private func albumButton(_ album: Album) -> some View {
        Button {
            choose(album)
        } label: {
            VStack(spacing: 0) {
                CoverArt(album: album)
                    .shadow(color: .black.opacity(0.15), radius: 4, y: 2)
                    .opacity(showsCovers ? 1 : 0)
                Ledge()
                    .padding(.horizontal, -Spacing.s)
                    .opacity(showsLedges ? 1 : 0)
                    .animation(.easeInOut(duration: 0.3), value: showsLedges)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(album.title), \(album.artist)")
        .accessibilityHint("Opens the album")
    }

    /// At most nine dots, around the page you are on.
    private var visibleDots: Range<Int> {
        let count = min(pages.count, 9)
        let first = min(max((currentPage ?? 0) - count / 2, 0), pages.count - count)
        return first..<first + count
    }

    private var pageDots: some View {
        HStack(spacing: Spacing.xs) {
            ForEach(visibleDots, id: \.self) { index in
                Circle()
                    .fill(Color.primary.opacity(index == (currentPage ?? 0) ? 0.9 : 0.15))
                    .frame(width: 4, height: 4)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Page \((currentPage ?? 0) + 1) of \(pages.count)")
    }
}

/// The dark strip under a record.
struct Ledge: View {
    static let height: CGFloat = 4

    var body: some View {
        UnevenRoundedRectangle(topLeadingRadius: 4, topTrailingRadius: 4)
            .fill(Color.ledge)
            .frame(height: Self.height)
    }
}
