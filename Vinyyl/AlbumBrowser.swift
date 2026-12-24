import SwiftUI

/// The two ways to look at albums.
enum AlbumLayout: String {
    case shelf
    case grid
}

/// Shows albums as a shelf or a grid. Used on the main screen and inside
/// each of your shelves, so both always look the same.
struct AlbumBrowser: View {
    let albums: [Album]
    let layout: AlbumLayout
    /// Runs when you choose an album.
    let choose: (Album) -> Void

    var body: some View {
        Group {
            switch layout {
            case .shelf:
                RecordShelf(albums: albums, choose: choose)
            case .grid:
                AlbumPager(pages: pages, choose: choose)
            }
        }
        // Start fresh when albums were added or removed.
        .id(albums.map(\.id))
    }

    /// The albums in groups of four: one group per page.
    private var pages: [[Album]] {
        stride(from: 0, to: albums.count, by: 4).map {
            Array(albums[$0..<min($0 + 4, albums.count)])
        }
    }
}

/// The round button that switches between shelf and grid.
struct LayoutButton: View {
    @Binding var layout: AlbumLayout

    var body: some View {
        Button {
            withAnimation { layout = layout == .shelf ? .grid : .shelf }
        } label: {
            // Shows the layout you switch to.
            Image(systemName: layout == .shelf ? "square.grid.2x2" : "books.vertical")
                .font(.subheadline)
                .frame(width: 44, height: 44)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .glassBackground(in: Circle())
        .accessibilityLabel(layout == .shelf ? "Show albums as a grid" : "Show albums as a shelf")
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}
