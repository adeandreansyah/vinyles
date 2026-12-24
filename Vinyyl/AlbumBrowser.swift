import SwiftUI

/// The two ways to look at albums.
enum AlbumLayout: String {
    case shelf
    case grid
}

/// Shows albums as a shelf or a grid. Used on the main screen and inside
/// each of your shelves, so both always look the same.
///
/// When you switch, the records themselves make the trip: off the wall, turn,
/// and drop into the shelf. Or out of the shelf and onto the wall.
struct AlbumBrowser: View {
    let albums: [Album]
    let layout: AlbumLayout
    /// Runs when you choose an album.
    let choose: (Album) -> Void

    private enum Stage {
        case wall, shelf
        /// Both are there: the empty ledges, and the shelf's records on their way.
        case moving
    }

    @State private var stage: Stage
    /// Where the moving records are going, or already are.
    @State private var isOnWall: Bool
    /// Follows `isOnWall` smoothly: 1 is as tall as the wall, 0 as the shelf.
    @State private var wallShare: CGFloat
    /// The wall's own covers. Hidden while the shelf's records stand in for them.
    @State private var showsWallCovers = true
    @State private var page: Int? = 0
    /// The record in the middle of the shelf, or the one pulled out.
    @State private var middle: Int
    @State private var landings = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(albums: [Album], layout: AlbumLayout, choose: @escaping (Album) -> Void) {
        self.albums = albums
        self.layout = layout
        self.choose = choose
        _stage = State(initialValue: layout == .shelf ? .shelf : .wall)
        _isOnWall = State(initialValue: layout == .grid)
        _wallShare = State(initialValue: layout == .grid ? 1 : 0)
        _middle = State(initialValue: Self.firstRecord(of: albums))
    }

    var body: some View {
        // The wall is taller than the shelf. What is below follows smoothly.
        BlendedHeight(wallShare: wallShare) {
            // The wall must come first, see `BlendedHeight`.
            if stage != .shelf {
                AlbumPager(pages: pages, currentPage: $page, showsCovers: showsWallCovers,
                           showsLedges: isOnWall, choose: choose)
                    .allowsHitTesting(stage == .wall)
            }
            if stage != .wall {
                RecordShelf(albums: albums, middle: $middle, wallPage: page ?? 0,
                            isOnWall: isOnWall, choose: choose)
                    .allowsHitTesting(stage == .shelf)
            }
        }
        // Start fresh when albums were added or removed.
        .id(albums.map(\.id))
        .onChange(of: albums.map(\.id)) { _, _ in
            page = 0
            middle = Self.firstRecord(of: albums)
        }
        .task(id: layout) { await rearrange() }
        // A small tap as each record lands.
        .sensoryFeedback(.impact(weight: .light, intensity: 0.7), trigger: landings)
    }

    /// Starts a few records in, so there are records on both sides.
    private static func firstRecord(of albums: [Album]) -> Int { min(3, albums.count / 2) }

    /// Moves the records to the layout you picked. If you tap the button again
    /// halfway, this stops and starts anew, and the records turn around.
    private func rearrange() async {
        let goal: Stage = layout == .shelf ? .shelf : .wall
        guard stage != goal else { return }
        guard !reduceMotion else {
            alignPlaces()
            isOnWall = goal == .wall
            showsWallCovers = true
            withAnimation(.easeInOut(duration: 0.25)) {
                stage = goal
                wallShare = goal == .wall ? 1 : 0
            }
            return
        }

        if stage != .moving {
            alignPlaces()
            isOnWall = goal == .shelf
            stage = .moving
        }
        showsWallCovers = false
        // Lets the records appear in their old places first.
        guard await pause(0.06) else { return }
        isOnWall = goal == .wall
        withAnimation(.smooth(duration: 0.7)) { wallShare = goal == .wall ? 1 : 0 }

        let count = min(4, albums.count - (page ?? 0) * 4)
        guard await pause(RecordTrip.landing) else { return }
        for _ in 0..<max(count, 1) {
            landings += 1
            guard await pause(RecordTrip.stagger) else { return }
        }
        guard await pause(RecordTrip.settling) else { return }

        if goal == .wall {
            // The wall's covers have a shadow, so they come in softly.
            withAnimation(.easeOut(duration: 0.15)) { showsWallCovers = true }
            guard await pause(0.2) else { return }
        }
        stage = goal
    }

    /// Makes the wall and the shelf show the same records.
    private func alignPlaces() {
        if layout == .grid {
            page = middle / 4
        } else if let page, middle / 4 != page {
            middle = min(page * 4 + 2, albums.count - 1)
        }
    }

    /// Waits, and says whether to go on.
    private func pause(_ seconds: Double) async -> Bool {
        try? await Task.sleep(for: .seconds(seconds))
        return !Task.isCancelled
    }

    /// The albums in groups of four: one group per page.
    private var pages: [[Album]] {
        stride(from: 0, to: albums.count, by: 4).map {
            Array(albums[$0..<min($0 + 4, albums.count)])
        }
    }
}

/// Puts the wall and the shelf on top of each other. While both are there, the
/// height is somewhere between the two, so nothing below has to jump.
private struct BlendedHeight: Layout {
    /// 1 is the first view's height, 0 the second's.
    var wallShare: CGFloat

    var animatableData: CGFloat {
        get { wallShare }
        set { wallShare = newValue }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let free = ProposedViewSize(width: proposal.width, height: nil)
        let sizes = subviews.map { $0.sizeThatFits(free) }
        guard let first = sizes.first, let last = sizes.last else { return .zero }
        return CGSize(width: proposal.width ?? max(first.width, last.width),
                      height: last.height + (first.height - last.height) * wallShare)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for view in subviews {
            view.place(at: bounds.origin, anchor: .topLeading,
                       proposal: ProposedViewSize(width: bounds.width, height: nil))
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
