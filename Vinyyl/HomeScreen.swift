import SwiftUI

/// The main screen: header, albums, and the record with its player.
/// Swipe up to pull the drawer with your shelves over it.
struct HomeScreen: View {
    /// Remembered between launches.
    @AppStorage("albumLayout") private var layout = AlbumLayout.shelf
    @State private var nowPlaying = NowPlaying(album: SampleData.albums[0],
                                               song: SampleData.albums[0].songs[0])
    /// The album whose page is open.
    @State private var openAlbum: Album?

    @State private var openShelf: Shelf?
    @State private var isDrawerOpen = false
    @State private var homeHeight: CGFloat = 0
    @State private var scrollPosition = ScrollPosition()

    var body: some View {
        NavigationStack {
            home
                .toolbarVisibility(.hidden, for: .navigationBar)
                .navigationDestination(item: $openAlbum) { album in
                    AlbumScreen(album: album, nowPlaying: $nowPlaying)
                }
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
        .overlay(alignment: .bottom) { BottomBar() }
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
            shelves: SampleData.shelves,
            openShelf: $openShelf,
            choose: { openAlbum = $0 },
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
                AlbumBrowser(albums: SampleData.albums, layout: layout) { openAlbum = $0 }
            }
            .padding(.bottom, Spacing.xxl)
            .background { BackgroundRings() }
            .zIndex(1) // Keeps the record's glow behind the albums.

            Spacer(minLength: 0)
            Turntable(nowPlaying: $nowPlaying)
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
