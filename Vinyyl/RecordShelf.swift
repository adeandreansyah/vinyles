import SwiftUI

/// Records standing on a shelf, spine towards you. Swipe to browse,
/// tap one to pull it out, and tap it again to open its page.
struct RecordShelf: View {
    let albums: [Album]
    /// Tells the browser which record is in the middle, or pulled out.
    @Binding var middle: Int
    /// The page of the wall that records come from and go to.
    let wallPage: Int
    /// True while the records hang on the wall instead.
    let isOnWall: Bool
    let choose: (Album) -> Void

    /// The record in the middle at the start.
    @State private var firstIndex: Int
    /// Which record is in the middle. 2.5 means halfway between the third and fourth.
    @State private var scroll: CGFloat
    @State private var opened: Int?
    @State private var scrollPosition = ScrollPosition()
    @State private var spacing: CGFloat = 0
    @State private var isSwiping = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(albums: [Album], middle: Binding<Int>, wallPage: Int, isOnWall: Bool,
         choose: @escaping (Album) -> Void) {
        self.albums = albums
        _middle = middle
        self.wallPage = wallPage
        self.isOnWall = isOnWall
        self.choose = choose
        let first = min(max(middle.wrappedValue, 0), albums.count - 1)
        _firstIndex = State(initialValue: first)
        _scroll = State(initialValue: CGFloat(first))
    }

    /// The record in the middle right now.
    private var middleIndex: Int {
        min(max(Int(scroll.rounded()), 0), albums.count - 1)
    }

    var body: some View {
        // VoiceOver can't outline records drawn in 3D, so it gets one plain
        // area the size of the shelf instead.
        shelfWithTouchFeedback
            .accessibilityHidden(true)
            .overlay { voiceOverArea }
            .onChange(of: opened ?? middleIndex) { _, new in middle = new }
    }

    private var shelfAndCaption: some View {
        VStack(spacing: Spacing.l) {
            Color.clear
                .aspectRatio(1 / ShelfGeometry.heightShare, contentMode: .fit)
                .overlay {
                    GeometryReader { proxy in
                        shelf(ShelfGeometry(width: proxy.size.width))
                    }
                }
            caption
                .opacity(isOnWall ? 0 : 1)
                .animation(.easeInOut(duration: 0.3), value: isOnWall)
        }
    }

    /// Small taps you can feel: one as each record passes the middle,
    /// and one when a record comes out.
    private var shelfWithTouchFeedback: some View {
        shelfAndCaption
            .sensoryFeedback(trigger: middleIndex) { (_: Int, _: Int) -> SensoryFeedback? in
                isSwiping ? .selection : nil
            }
            .sensoryFeedback(trigger: opened) { (_: Int?, new: Int?) -> SensoryFeedback? in
                new == nil ? nil : .impact(weight: .light)
            }
    }

    private var voiceOverArea: some View {
        Color.clear
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityLabel("Albums")
            .accessibilityValue(voiceOverValue)
            .accessibilityHint("Swipe up or down to change record. Double tap to open the album.")
            .accessibilityAdjustableAction { direction in
                step(direction == .increment ? 1 : -1)
            }
            .accessibilityAction {
                if let opened { tap(opened) } else { step(0) }
            }
    }

    private var voiceOverValue: String {
        guard let opened else { return "No record pulled out" }
        return "\(albums[opened].title), \(albums[opened].artist)"
    }

    private func shelf(_ geometry: ShelfGeometry) -> some View {
        // The real scrolling is done by an empty, invisible scroll view.
        // The records are drawn on top and follow it.
        ScrollView(.horizontal) {
            Color.clear
                .frame(width: geometry.width + CGFloat(albums.count - 1) * geometry.spacing,
                       height: geometry.side)
        }
        .scrollIndicators(.hidden)
        .scrollPosition($scrollPosition)
        // Begins with this record in the middle. 0 is the first record, 1 the last.
        .defaultScrollAnchor(UnitPoint(x: CGFloat(firstIndex) / CGFloat(max(albums.count - 1, 1)), y: 0))
        .scrollTargetBehavior(SettleOnRecord(spacing: geometry.spacing))
        .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.x } action: { _, offset in
            guard geometry.spacing > 0 else { return }
            scroll = offset / geometry.spacing
        }
        .onScrollPhaseChange { _, phase in
            isSwiping = phase == .interacting || phase == .decelerating
            // Swiping puts a pulled-out record back.
            if phase == .interacting, opened != nil { open(nil) }
        }
        .contentShape(.rect)
        .onTapGesture { point in
            tap(geometry.record(at: point, scroll: scroll, opened: opened, count: albums.count))
        }
        .overlay {
            records(geometry)
                .allowsHitTesting(false)
        }
        .onChange(of: geometry.spacing, initial: true) { _, new in spacing = new }
    }

    private func records(_ geometry: ShelfGeometry) -> some View {
        ZStack(alignment: .topLeading) {
            // Only draw records close enough to be seen.
            ForEach(nearbyRecords, id: \.element.id) { index, album in
                let pose = geometry.pose(of: index, scroll: scroll, opened: opened)
                let trip = trip(of: index, resting: pose, geometry)
                Record(album: album, geometry: geometry, pose: pose, trip: trip)
                    .animation(trip.animation, value: isOnWall)
                    .zIndex(opened == index ? 1 : -Double(abs(pose.x)))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func trip(of index: Int, resting: ShelfGeometry.Pose, _ geometry: ShelfGeometry) -> RecordTrip {
        let turn = index - wallPage * 4
        return RecordTrip(wall: geometry.wallPose(of: index, page: wallPage, resting: resting),
                          turn: (0..<4).contains(turn) ? turn : nil,
                          isOnWall: isOnWall)
    }

    private var nearbyRecords: [(offset: Int, element: Album)] {
        let first = max(middleIndex - 8, 0), last = min(middleIndex + 8, albums.count - 1)
        return (first...last).map { ($0, albums[$0]) }
    }

    private var caption: some View {
        // Both texts are always there, so the screen doesn't jump when one appears.
        let album = albums[opened ?? 0]
        return ZStack {
            Text("Tap a record to pull it out")
                .style(.caption)
                .foregroundStyle(.secondary)
                .opacity(opened == nil ? 1 : 0)
            VStack(spacing: Spacing.xs) {
                Text(album.title).style(.title)
                Text(album.artist).style(.caption).foregroundStyle(.secondary)
            }
            .opacity(opened == nil ? 0 : 1)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, Spacing.xl)
    }

    private func tap(_ index: Int?) {
        if let index, index == opened {
            choose(albums[index])
        } else {
            open(index)
        }
    }

    private func open(_ index: Int?) {
        withAnimation(reduceMotion ? nil : .spring(duration: 0.5, bounce: 0.15)) {
            opened = index
        }
    }

    /// Used by VoiceOver to move one record at a time.
    private func step(_ amount: Int) {
        let current = opened ?? middleIndex
        let next = min(max(current + amount, 0), albums.count - 1)
        // Keep the shelf near the record, so it is always drawn.
        scrollPosition.scrollTo(x: CGFloat(next) * spacing)
        open(next)
    }
}

/// Lets a swipe glide freely, but always stop with a record in the middle.
private struct SettleOnRecord: ScrollTargetBehavior {
    let spacing: CGFloat

    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        guard spacing > 0 else { return }
        target.rect.origin.x = (target.rect.origin.x / spacing).rounded() * spacing
    }
}

/// One record: a spine and a cover on each side.
private struct Record: View {
    let album: Album
    let geometry: ShelfGeometry
    let pose: ShelfGeometry.Pose
    let trip: RecordTrip

    var body: some View {
        ZStack(alignment: .topLeading) {
            cover(shadowTowards: .leading)
                .modifier(effect(.left))
            cover(shadowTowards: .trailing)
                .modifier(effect(.right))
            spine
                .modifier(effect(.spine))
        }
    }

    private func effect(_ face: ShelfGeometry.Face) -> FaceEffect {
        FaceEffect(geometry: geometry, face: face, pose: pose, trip: trip, progress: trip.isOnWall ? 1 : 0)
    }

    private func cover(shadowTowards back: UnitPoint) -> some View {
        CoverArt(album: album)
            .frame(width: geometry.side, height: geometry.side)
            .overlay {
                // Covers get darker towards the back of the shelf.
                LinearGradient(colors: [.clear, .black.opacity(0.35)],
                               startPoint: back == .leading ? .trailing : .leading,
                               endPoint: back)
                    .opacity(trip.isOnWall && trip.turn != nil ? 0 : 1 - pose.openness)
            }
            .overlay { Rectangle().strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5) }
    }

    private var spine: some View {
        Text(album.title)
            .font(.custom("PlusJakartaSans-Bold", fixedSize: geometry.thickness * 0.68))
            .foregroundStyle(AlbumColors(album: album).isWhite ? .black : .white)
            .lineLimit(1)
            .padding(.horizontal, Spacing.l)
            .frame(width: geometry.side, height: geometry.thickness)
            .background(album.mainColor)
            .overlay(Color.black.opacity(0.15))
            .rotationEffect(.degrees(90))
            .frame(width: geometry.thickness, height: geometry.side)
    }
}

/// Bends a flat face into place. SwiftUI animates the pose and the trip for us.
private struct FaceEffect: GeometryEffect {
    let geometry: ShelfGeometry
    let face: ShelfGeometry.Face
    /// How it stands on the shelf.
    var pose: ShelfGeometry.Pose
    let trip: RecordTrip
    /// 0 on the shelf, 1 on the wall.
    var progress: CGFloat

    typealias Pair = AnimatablePair<CGFloat, CGFloat>

    var animatableData: AnimatablePair<AnimatablePair<Pair, Pair>, CGFloat> {
        get {
            AnimatablePair(AnimatablePair(Pair(pose.x, pose.openness), Pair(pose.scale, pose.slide)), progress)
        }
        set {
            let shelf = newValue.first
            pose = ShelfGeometry.Pose(x: shelf.first.first,
                                      openness: shelf.first.second,
                                      scale: shelf.second.first,
                                      slide: shelf.second.second)
            progress = newValue.second
        }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        // Most of the time the record just stands on the shelf.
        let current = progress == 0 ? pose : trip.pose(at: progress, shelf: pose, side: geometry.side)
        return geometry.transform(face: face, pose: current, size: size)
            // Faces pointing away from you shrink to a dot too small to see.
            ?? ProjectionTransform(CGAffineTransform(translationX: geometry.width / 2,
                                                     y: geometry.side / 2)
                .scaledBy(x: 0.0001, y: 0.0001))
    }
}

#Preview {
    RecordShelf(albums: SampleData.albums, middle: .constant(3), wallPage: 0, isOnWall: false) { _ in }
}
