import SwiftUI

/// Albums on small ledges, four to a page. Swipe sideways for more.
struct AlbumPager: View {
    let pages: [[Album]]
    @Binding var selection: Album
    @State private var currentPage: Int? = 0

    private let columns = [
        GridItem(.flexible(), spacing: Spacing.xxl),
        GridItem(.flexible(), spacing: Spacing.xxl),
    ]

    var body: some View {
        VStack(spacing: Spacing.xl) {
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 0) {
                    ForEach(pages.indices, id: \.self) { index in
                        LazyVGrid(columns: columns, spacing: Spacing.xl) {
                            ForEach(pages[index]) { album in
                                albumButton(album)
                            }
                        }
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
        }
    }

    private func albumButton(_ album: Album) -> some View {
        Button {
            selection = album
        } label: {
            VStack(spacing: 0) {
                CoverArt(album: album)
                    .shadow(color: .black.opacity(0.15), radius: 4, y: 2)
                Ledge()
                    .padding(.horizontal, -Spacing.s)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(album.title), \(album.artist)")
        .accessibilityHint("Puts this record on the turntable")
        .accessibilityAddTraits(selection == album ? .isSelected : [])
    }

    private var pageDots: some View {
        HStack(spacing: Spacing.xs) {
            ForEach(pages.indices, id: \.self) { index in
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
    var body: some View {
        UnevenRoundedRectangle(topLeadingRadius: 4, topTrailingRadius: 4)
            .fill(Color.ledge)
            .frame(height: 4)
    }
}
