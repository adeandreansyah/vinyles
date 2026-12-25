import SwiftUI

/// The main screen: header, albums, and the record with its player.
/// Swipe up to pull the drawer with your shelves over it.
struct HomeScreen: View {
    let library: MusicLibrary
    let player: Player

    /// Remembered between launches.
    @AppStorage("albumLayout") private var layout = AlbumLayout.shelf
    /// The pages that are open, on top of each other.
    @State private var pages: [Page] = []
    @State private var search: SearchModel

    @State private var openShelf: Shelf?
    @State private var isDrawerOpen = false
    @State private var homeHeight: CGFloat = 0
    @State private var scrollPosition = ScrollPosition()

    private enum Page: Hashable {
        /// An album, and the song to start with if you picked one.
        case album(Album, Song?)
        case artist(Artist)
    }

    init(library: MusicLibrary, player: Player) {
        self.library = library
        self.player = player
        _search = State(initialValue: SearchModel(library: library))
    }

    var body: some View {
        NavigationStack(path: $pages) {
            ZStack {
                home
                    .accessibilityHidden(search.isOpen)
                if search.isOpen {
                    SearchScreen(search: search, open: open)
                        .transition(.opacity)
                }
            }
            .overlay(alignment: .bottom) { BottomBar(search: search) }
            .toolbarVisibility(.hidden, for: .navigationBar)
            .navigationDestination(for: Page.self) { page in
                switch page {
                case .album(let album, let song):
                    AlbumScreen(album: album, player: player, wanted: song)
                case .artist(let artist):
                    ArtistScreen(artist: artist, library: library, open: open)
                }
            }
        }
        .alert("Can't Play This Song", isPresented: hasProblem) {} message: {
            Text(player.problem ?? "")
        }
    }

    private var hasProblem: Binding<Bool> {
        Binding { player.problem != nil } set: { if !$0 { player.problem = nil } }
    }

    private func open(_ album: Album) {
        pages.append(.album(library.withSongs(album), nil))
    }

    private func open(_ hit: SearchHit) {
        search.hideKeyboard()
        switch hit {
        case .album(let album): open(album)
        case .artist(let artist): pages.append(.artist(artist))
        case .song(let found): pages.append(.album(library.album(for: found), found.song))
        }
    }

    private var home: some View {
        GeometryReader { proxy in
            page(DrawerGeometry(
                viewHeight: proxy.size.height + proxy.safeAreaInsets.top + proxy.safeAreaInsets.bottom,
                topInset: proxy.safeAreaInsets.top,
                bottomInset: proxy.safeAreaInsets.bottom,
                homeHeight: homeHeight
            ))
        }
        .background(Color(.systemBackground))
        // Stays put behind the search page when the keyboard comes up.
        .ignoresSafeArea(.keyboard)
    }

    private func page(_ drawer: DrawerGeometry) -> some View {
        ScrollView {
            VStack(spacing: 0) {
                mainScreen(drawer)
                shelves(drawer)
            }
        }
        .scrollIndicators(.hidden)
        .scrollPosition($scrollPosition)
        .scrollTargetBehavior(SettleDrawer(drawer: drawer))
        .onScrollGeometryChange(for: Bool.self) { geometry in
            geometry.contentOffset.y > drawer.closed + 1
        } action: { _, isOpen in
            isDrawerOpen = isOpen
            // A closed drawer always starts at the list of shelves again.
            if !isOpen { openShelf = nil }
        }
        .onChange(of: openShelf?.id) { _, id in
            // Opening a shelf also pulls the drawer up.
            if id != nil { move(drawer, open: true) }
        }
        .ignoresSafeArea()
    }

    private func shelves(_ drawer: DrawerGeometry) -> some View {
        ShelfDrawer(
            shelves: library.shelves,
            openShelf: $openShelf,
            choose: open,
            isOpen: isDrawerOpen,
            toggle: { move(drawer, open: !isDrawerOpen) }
        )
        .padding(.bottom, drawer.bottomInset + DrawerGeometry.barHeight)
        .frame(minHeight: drawer.drawerHeight, alignment: .top)
        .background { DrawerBackground() }
    }

    private func mainScreen(_ drawer: DrawerGeometry) -> some View {
        VStack(spacing: 0) {
            VStack(spacing: Spacing.xl) {
                HomeHeader(layout: $layout)
                AlbumBrowser(albums: library.albums, layout: layout, choose: open)
            }
            .padding(.bottom, Spacing.xxl)
            .background { BackgroundRings() }
            .zIndex(1) // Keeps the record's glow behind the albums.

            Spacer(minLength: 0)
            Turntable(player: player)
        }
        .padding(.top, drawer.topInset)
        .frame(minHeight: drawer.minimumHomeHeight)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { homeHeight = $0 }
        .accessibilityHidden(isDrawerOpen)
        .visualEffect { [closed = drawer.closed, open = drawer.open] content, proxy in
            // Moves down exactly as fast as the page scrolls up, so it seems to
            // stand still. It also steps back a little as the drawer covers it.
            let scrolled = -proxy.frame(in: .scrollView(axis: .vertical)).minY
            let covered = max(0, scrolled - closed)
            let progress = min(1, covered / (open - closed))
            let size: CGFloat = 1 - 0.06 * progress
            let fade: Double = 1 - 0.6 * Double(progress)
            return content
                .scaleEffect(size, anchor: .top)
                .opacity(fade)
                .offset(y: covered)
        }
    }

    private func move(_ drawer: DrawerGeometry, open: Bool) {
        withAnimation {
            scrollPosition.scrollTo(y: open ? drawer.open : drawer.closed)
        }
    }
}

/// Makes the drawer stop either open or closed.
private struct SettleDrawer: ScrollTargetBehavior {
    let drawer: DrawerGeometry

    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        target.rect.origin.y = drawer.settle(target: target.rect.origin.y,
                                             start: context.originalTarget.rect.origin.y)
    }
}

private struct HomeHeader: View {
    @Binding var layout: AlbumLayout

    var body: some View {
        HStack {
            Text("Vinyyl")
                .style(.header)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            LayoutButton(layout: $layout)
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
    RootScreen()
}

#Preview("Dark") {
    RootScreen()
        .preferredColorScheme(.dark)
}

#Preview("Largest text") {
    RootScreen()
        .environment(\.dynamicTypeSize, .accessibility5)
}
