import SwiftUI

/// An album's page. New albums are sealed: peel the strip to open them.
/// Choosing a song sends the record from its sleeve to the turntable.
struct AlbumScreen: View {
    let player: Player
    /// A song you picked in search. It starts once the album is open.
    private let wanted: Song?
    /// Albums from Apple's catalogue get their songs after the page opens.
    @State private var album: Album
    @State private var songProblem: String?
    @State private var hasPlayedWanted = false

    init(album: Album, player: Player, wanted: Song? = nil) {
        _album = State(initialValue: album)
        self.player = player
        self.wanted = wanted
    }

    @AppStorage("openedAlbums") private var openedAlbums = OpenedAlbums()
    @State private var isJustOpened = false
    @State private var record = RecordPlace.sleeve
    @State private var cover = CGRect.zero
    @State private var playerHeight: CGFloat = 0
    @State private var timesLanded = 0
    @State private var story: AlbumStory?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Where the record is on its way to the turntable.
    private enum RecordPlace {
        case sleeve, pulledOut, turntable
    }

    private var nowPlaying: NowPlaying { player.nowPlaying }
    /// Only albums you have never listened to are sealed. See also `Demo`.
    private var isSealed: Bool {
        if isJustOpened { return false }
        if Demo.sealsEveryAlbum { return !Demo.peeled.contains(album) }
        return !album.hasBeenPlayed && !openedAlbums.contains(album)
    }
    private var colors: AlbumColors { AlbumColors(album: album) }

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .bottom) {
                content(width: proxy.size.width)
                if !isSealed {
                    player(in: proxy)
                }
            }
            .coordinateSpace(.named("page"))
        }
        .background { background }
        .foregroundStyle(Color.primary)
        .environment(\.colorScheme, colors.scheme)
        .sensoryFeedback(.impact(weight: .medium), trigger: timesLanded)
        .toolbar { toolbarButtons }
        // While the album is sealed, swiping right peels it instead of going back.
        .navigationBarBackButtonHidden(showsOwnBackButton)
        .toolbarRole(.editor)
        .modifier(TopBar(colors: colors, canSwipeBack: !isSealed))
        .toolbarColorScheme(colors.scheme, for: .navigationBar)
        .tint(colors.isWhite ? .black : .white)
        .task {
            guard album.extras == nil, let found = await AlbumStories.shared.story(for: album) else { return }
            withAnimation { story = found }
        }
        .task { await loadSongs() }
        .task(id: isReadyForWanted) { await playWanted() }
        .onAppear {
            if !isSealed, nowPlaying.album.id == album.id { record = .turntable }
        }
    }

    // MARK: Coming from search

    private func loadSongs() async {
        guard album.songs.isEmpty, album.catalogueID != nil else { return }
        songProblem = nil
        do {
            let songs = try await Catalogue.shared.songs(on: album)
            withAnimation { album.songs = songs }
            if songs.isEmpty { songProblem = "Apple Music has no songs for this album." }
        } catch is CancellationError {
        } catch {
            songProblem = "The songs didn't load. Check your internet connection."
        }
    }

    private var isReadyForWanted: Bool {
        wanted != nil && !hasPlayedWanted && !isSealed && !album.songs.isEmpty
    }

    private func playWanted() async {
        guard isReadyForWanted, let wanted, let song = album.songs.first(where: { $0.isSame(as: wanted) }) else { return }
        // First lets the page arrive, or the plastic come off.
        guard (try? await Task.sleep(for: .seconds(0.9))) != nil else { return }
        hasPlayedWanted = true
        if record == .sleeve || nowPlaying.song != song || !nowPlaying.isPlaying { play(song) }
    }

    private var background: some View {
        LinearGradient(colors: [colors.top, colors.bottom], startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea(edges: .bottom)
            .background { colors.top.ignoresSafeArea() }
    }

    private var showsOwnBackButton: Bool {
        isSealed || !SystemLook.hasRoundTopButtons
    }

    @ToolbarContentBuilder
    private var toolbarButtons: some ToolbarContent {
        if showsOwnBackButton {
            ToolbarItem(placement: .topBarLeading) {
                Button { dismiss() } label: {
                    TopButtonIcon(symbol: "chevron.backward")
                        .environment(\.colorScheme, colors.scheme)
                }
                .accessibilityLabel("Back")
            }
        }
        ToolbarItem(placement: .topBarTrailing) {
            // Not connected yet.
            Button {} label: {
                TopButtonIcon(symbol: "ellipsis")
                    .environment(\.colorScheme, colors.scheme)
            }
                .accessibilityLabel("More")
        }
    }

    // MARK: The page

    private func content(width: CGFloat) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                AlbumInfo(album: album)
                    .padding(.horizontal, Spacing.l)
                    .padding(.top, Spacing.l)
                sleeve(width: width)
                    .padding(.horizontal, Spacing.l)
                    .padding(.vertical, Spacing.xl)
                if let about = album.extras?.about ?? story?.text {
                    AlbumAbout(text: about, source: story?.page, shortLength: isSealed ? 4 : 2)
                        .foregroundStyle(colors.quietText)
                        .padding(.horizontal, Spacing.l)
                        // Fades in once the lines below have moved out of the way.
                        .transition(AnyTransition.opacity.animation(.easeIn(duration: 0.25).delay(0.2)))
                }
                if !isSealed {
                    openedContent
                        .transition(.opacity)
                }
                ReleaseDetails(album: album)
                    .foregroundStyle(colors.quietText)
                    .padding(.horizontal, Spacing.l)
                    .padding(.vertical, Spacing.xl)
            }
        }
        .scrollIndicators(.hidden)
        // Leaves room to scroll the last lines out from behind the record.
        .contentMargins(.bottom, record == .sleeve ? 0 : playerHeight + discSize(width) / 2,
                        for: .scrollContent)
    }

    @ViewBuilder
    private var openedContent: some View {
        Separator()
            .padding(.top, Spacing.l)
        AlbumButtons(color: colors.isWhite ? .white : colors.bottom, isPlaying: isPlayingThisAlbum) {
            if record == .turntable {
                player.togglePlaying()
            } else if let first = album.songs.first {
                play(first)
            }
        }
        .padding(.horizontal, Spacing.l)
        .padding(.vertical, Spacing.xl)
        if let songProblem {
            VStack(alignment: .leading, spacing: Spacing.m) {
                Text(songProblem).style(.body)
                Button("Try Again") { Task { await loadSongs() } }
            }
            .padding(.horizontal, Spacing.l)
        } else if album.songs.isEmpty, album.catalogueID != nil {
            ProgressView()
                .frame(maxWidth: .infinity)
        }
        ForEach(album.songs) { song in
            SongRow(song: song, isCurrent: record != .sleeve && nowPlaying.song == song,
                    quietText: colors.quietText) {
                play(song)
            }
        }
    }

    private var isPlayingThisAlbum: Bool {
        record != .sleeve && nowPlaying.isPlaying
    }

    // MARK: The cover and its record

    /// The width of an opened cover, compared to the page.
    private let openedShare: CGFloat = 0.636

    /// The cover, with the record sticking out behind it once it is open.
    private func sleeve(width: CGFloat) -> some View {
        let side = isSealed ? width - Spacing.l * 2 : width * openedShare
        // The record never changes size. While sealed, it is hidden behind the cover.
        // Resizing it while it slides out made the picture in the middle flicker.
        let size = sleeveDiscSize(width * openedShare)
        return SealedCover(album: album, colors: colors, isSealed: isSealed, side: side) {
            withAnimation(reduceMotion ? nil : .spring(duration: 0.6, bounce: 0.2)) {
                isJustOpened = true
            }
            openedAlbums.insert(album)
            Demo.peeled.insert(album)
        }
        .background {
            RecordDisc(album: album)
                .frame(width: size, height: size)
                .offset(x: discOffset(side: side, size: size))
                .opacity(record == .turntable ? 0 : 1)
                .animation(nil, value: record == .turntable)
                .accessibilityHidden(true)
        }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("page")) } action: { cover = $0 }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// How far the record sticks out: hidden, half out, or all the way out.
    private func discOffset(side: CGFloat, size: CGFloat) -> CGFloat {
        if isSealed { return 0 }
        return record == .sleeve ? side * 0.44 : (side + size) / 2
    }

    private func sleeveDiscSize(_ side: CGFloat) -> CGFloat { side * 0.935 }

    /// The size of the record on the turntable.
    private func discSize(_ width: CGFloat) -> CGFloat { width * 0.64 }

    // MARK: The turntable

    private func player(in proxy: GeometryProxy) -> some View {
        let width = proxy.size.width
        // The record stands in the slot at the top of the player.
        let slot = proxy.size.height - playerHeight + AlbumPlayer.slotInset
        let size = discSize(width)
        let isLanded = record == .turntable
        let startSize = sleeveDiscSize(cover.width)

        return ZStack(alignment: .bottom) {
            AlbumPlayer(player: player)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { playerHeight = $0 }
                .offset(y: record == .sleeve ? playerHeight + 300 : 0)
                .accessibilityHidden(record == .sleeve)

            Color.clear
                .overlay {
                    RecordDisc(album: album, isSpinning: isLanded && isPlayingThisAlbum)
                        .frame(width: size, height: size)
                        .opacity(isLanded ? 1 : 0)
                        .animation(nil, value: isLanded)
                        .scaleEffect(isLanded ? 1 : startSize / size)
                        .rotationEffect(.degrees(isLanded ? 360 : 0))
                        .position(x: isLanded ? width / 2 : cover.maxX + startSize / 2,
                                  y: isLanded ? slot : cover.midY)
                }
                .frame(height: max(0, slot))
                .clipped() // The lower half disappears into the slot.
                .frame(maxHeight: .infinity, alignment: .top)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    private func play(_ song: Song) {
        player.choose(song, on: album)
        guard record == .sleeve else {
            // Already on the turntable. On its way there, it starts by itself.
            if record == .turntable { player.start() }
            return
        }
        guard !reduceMotion else {
            record = .turntable
            player.start()
            timesLanded += 1
            return
        }
        // First out of the sleeve, then over to the turntable.
        withAnimation(.easeInOut(duration: 0.35)) {
            record = .pulledOut
        } completion: {
            withAnimation(.spring(duration: 0.7, bounce: 0.2), completionCriteria: .logicallyComplete) {
                record = .turntable
            } completion: {
                timesLanded += 1
                player.start() // The music starts when the record lands.
            }
        }
    }
}

/// The colored area behind the buttons at the top of the page.
private struct TopBar: ViewModifier {
    let colors: AlbumColors
    let canSwipeBack: Bool

    func body(content: Content) -> some View {
        if SystemLook.hasRoundTopButtons {
            content
                .toolbarBackground(colors.top, for: .navigationBar)
                .toolbarBackgroundVisibility(.visible, for: .navigationBar)
        } else {
            // iOS 18 draws a thin line under its own bar. So hide that bar,
            // and color the same area here without the line.
            content
                .safeAreaInset(edge: .top, spacing: 0) {
                    Color.clear
                        .frame(height: 0)
                        .background(colors.top, ignoresSafeAreaEdges: .top)
                }
                .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
                .background { OlderNavigationHelp(canSwipeBack: canSwipeBack) }
        }
    }
}

/// iOS 18 turns off swiping back when a page has its own back button. This turns
/// it on again. (iOS picks a clock color that suits the page by itself.)
struct OlderNavigationHelp: UIViewControllerRepresentable {
    let canSwipeBack: Bool

    final class Controller: UIViewController, UIGestureRecognizerDelegate {
        var canSwipeBack = false
        private weak var usualDelegate: UIGestureRecognizerDelegate?

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            guard let swipe = navigationController?.interactivePopGestureRecognizer,
                  swipe.delegate !== self else { return }
            usualDelegate = swipe.delegate
            swipe.delegate = self
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            if let swipe = navigationController?.interactivePopGestureRecognizer, swipe.delegate === self {
                swipe.delegate = usualDelegate
            }
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            canSwipeBack && (navigationController?.viewControllers.count ?? 0) > 1
        }
    }

    func makeUIViewController(context: Context) -> Controller { Controller() }

    func updateUIViewController(_ controller: Controller, context: Context) {
        controller.canSwipeBack = canSwipeBack
    }
}

/// The icon of a button at the top of the page, in a glass-like circle.
struct TopButtonIcon: View {
    let symbol: String
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        if SystemLook.hasRoundTopButtons {
            Image(systemName: symbol) // iOS adds the glass circle itself.
        } else {
            Image(systemName: symbol)
                .font(.subheadline)
                .foregroundStyle(Color.primary)
                .frame(width: 40, height: 40)
                .background(Color.primary.opacity(colorScheme == .light ? 0.06 : 0.2), in: .circle)
                .overlay {
                    Circle().strokeBorder(
                        LinearGradient(colors: [.white.opacity(0.6), Color.primary.opacity(0.2)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing),
                        lineWidth: 1)
                }
                .contentShape(.circle)
        }
    }
}

/// The player at the bottom of the page, with the slot the record stands in.
private struct AlbumPlayer: View {
    let player: Player

    /// From the top of the panel to the slot.
    static let slotInset = Spacing.s

    var body: some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(.black)
                .frame(height: 8)
                .containerRelativeFrame(.horizontal) { width, _ in width * 0.73 }
                .padding(.top, Self.slotInset)
                .accessibilityHidden(true)
            PlayerBar(player: player)
        }
        .frame(maxWidth: .infinity)
        .foregroundStyle(Color.primary)
        .background {
            UnevenRoundedRectangle(topLeadingRadius: Radius.medium, topTrailingRadius: Radius.medium)
                .fill(.regularMaterial)
                .ignoresSafeArea(edges: .bottom)
        }
        // Light, like the design, so its text is dark.
        .environment(\.colorScheme, .light)
    }
}

#Preview("Sealed") {
    @Previewable @State var library = MusicLibrary(usesSamples: true)
    NavigationStack {
        if let player = library.player {
            AlbumScreen(album: SampleData.albums[2], player: player)
        }
    }
}
