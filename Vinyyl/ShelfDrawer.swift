import SwiftUI

/// The drawer at the bottom. It shows your shelves, or the albums inside one.
struct ShelfDrawer: View {
    let shelves: [Shelf]
    @Binding var openShelf: Shelf?
    let choose: (Album) -> Void
    let isOpen: Bool
    let toggle: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            handle
            if let shelf = openShelf {
                ShelfContents(shelf: shelf, choose: choose) {
                    withAnimation { openShelf = nil }
                }
                .transition(.move(edge: .trailing).combined(with: .opacity))
            } else {
                ShelfList(shelves: shelves) { shelf in
                    withAnimation { openShelf = shelf }
                }
                .transition(.move(edge: .leading).combined(with: .opacity))
            }
        }
    }

    /// Swipe anywhere to move the drawer, or tap here.
    private var handle: some View {
        Button(action: toggle) {
            Capsule()
                .fill(Color.primary.opacity(0.15))
                .frame(width: 36, height: 4)
                .frame(maxWidth: .infinity)
                .padding(.top, Spacing.s)
                .padding(.bottom, Spacing.l)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isOpen ? "Close shelves" : "Open shelves")
    }
}

/// The drawer's white panel with rounded top corners.
struct DrawerBackground: View {
    var body: some View {
        UnevenRoundedRectangle(topLeadingRadius: Radius.large, topTrailingRadius: Radius.large)
            .fill(Color(.systemBackground))
            .shadow(color: .black.opacity(0.08), radius: 12, y: -2)
            // Keeps going below, so pulling past the end never shows a gap.
            .padding(.bottom, -600)
    }
}

/// All your shelves.
private struct ShelfList: View {
    let shelves: [Shelf]
    let open: (Shelf) -> Void
    @Environment(\.dynamicTypeSize) private var textSize

    private var columns: [GridItem] {
        // One column when the text is very large, so names have room.
        let count = textSize.isAccessibilitySize ? 1 : 2
        return Array(repeating: GridItem(.flexible(), spacing: Spacing.xl, alignment: .top),
                     count: count)
    }

    var body: some View {
        LazyVGrid(columns: columns, spacing: Spacing.xxl) {
            ForEach(shelves) { shelf in
                Button { open(shelf) } label: { ShelfCard(shelf: shelf) }
                    .buttonStyle(.plain)
                    .accessibilityHint("Shows the albums in this shelf")
            }
        }
        .padding(.horizontal, Spacing.xl)
    }
}

/// The albums inside one shelf, as a shelf or a grid.
private struct ShelfContents: View {
    let shelf: Shelf
    let choose: (Album) -> Void
    let goBack: () -> Void
    /// Remembered separately from the main screen.
    @AppStorage("shelfLayout") private var layout = AlbumLayout.shelf

    var body: some View {
        VStack(spacing: Spacing.xl) {
            HStack(spacing: Spacing.m) {
                Button(action: goBack) {
                    Image(systemName: "chevron.backward")
                        .font(.subheadline)
                        .frame(width: 44, height: 44)
                        .contentShape(.circle)
                }
                .buttonStyle(.plain)
                .glassBackground(in: Circle())
                .accessibilityLabel("Back to shelves")
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)

                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(shelf.name).style(.header)
                        .accessibilityAddTraits(.isHeader)
                    Text("\(shelf.albums.count) Albums").style(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                LayoutButton(layout: $layout)
            }
            .padding(.horizontal, Spacing.xl)

            AlbumBrowser(albums: shelf.albums, layout: layout, choose: choose)
        }
    }
}

/// A stack of covers that fades into the shelf's name.
private struct ShelfCard: View {
    let shelf: Shelf

    var body: some View {
        VStack(spacing: -Spacing.l) {
            Color.clear
                .aspectRatio(1.3, contentMode: .fit)
                .overlay(alignment: .top) {
                    ZStack(alignment: .top) {
                        ForEach(Array(shelf.covers.enumerated()), id: \.offset) { index, album in
                            CoverArt(album: album, showsTitle: false)
                                .clipShape(.rect(cornerRadius: Radius.small))
                                .padding(.top, CGFloat(index) * Spacing.m)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true) // Keep covers full width.
                }
                .clipped()
                .mask {
                    LinearGradient(stops: [.init(color: .black, location: 0.7),
                                           .init(color: .clear, location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                }
                .accessibilityHidden(true)

            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(shelf.name).style(.title)
                    Text("\(shelf.albums.count) Albums").style(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "person.crop.circle.fill")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, Spacing.xs)
        }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}
