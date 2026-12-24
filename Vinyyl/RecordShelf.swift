import SwiftUI

/// Records standing on a shelf, spine towards you. Swipe to browse,
/// tap one to pull it out, and tap it again to open its page.
struct RecordShelf: View {
    let albums: [Album]
    let choose: (Album) -> Void

    /// Which record is in the middle. 2.5 means halfway between the third and fourth.
    @State private var scroll: CGFloat = 0
    @State private var opened: Int?
    @State private var scrollPosition = ScrollPosition()
    @State private var spacing: CGFloat = 0
    @State private var isSwiping = false
    /// Once you have touched the shelf, it stays where you left it.
    @State private var hasMoved = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Starts a few records in, so there are records on both sides.
    private var firstIndex: Int { min(3, albums.count / 2) }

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
        .scrollTargetBehavior(SettleOnRecord(spacing: geometry.spacing))
        .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.x } action: { _, offset in
            guard geometry.spacing > 0 else { return }
            scroll = offset / geometry.spacing
        }
        .onScrollPhaseChange { _, phase in
            isSwiping = phase == .interacting || phase == .decelerating
            if phase == .interacting { hasMoved = true }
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
        // The shelf only gets its real width after it appears, so this waits for it.
        .onScrollGeometryChange(for: CGFloat.self) { $0.contentSize.width } action: { _, _ in
            goToStart(geometry)
        }
        .onAppear { goToStart(geometry) }
    }

    private func goToStart(_ geometry: ShelfGeometry) {
        spacing = geometry.spacing
        guard !hasMoved, spacing > 0 else { return }
        scrollPosition.scrollTo(x: CGFloat(firstIndex) * spacing)
    }

    private func records(_ geometry: ShelfGeometry) -> some View {
        ZStack(alignment: .topLeading) {
            // Only draw records close enough to be seen.
            ForEach(nearbyRecords, id: \.element.id) { index, album in
                let pose = geometry.pose(of: index, scroll: scroll, opened: opened)
                Record(album: album, geometry: geometry, pose: pose)
                    .zIndex(opened == index ? 1 : -Double(abs(pose.x)))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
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
        hasMoved = true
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
        FaceEffect(geometry: geometry, face: face, pose: pose)
    }

    private func cover(shadowTowards back: UnitPoint) -> some View {
        CoverArt(album: album)
            .frame(width: geometry.side, height: geometry.side)
            .overlay {
                // Covers get darker towards the back of the shelf.
                LinearGradient(colors: [.clear, .black.opacity(0.35)],
                               startPoint: back == .leading ? .trailing : .leading,
                               endPoint: back)
                    .opacity(1 - pose.openness)
            }
            .overlay { Rectangle().strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5) }
    }

    private var spine: some View {
        Text(album.title)
            .font(.custom("PlusJakartaSans-Bold", fixedSize: geometry.thickness * 0.68))
            .foregroundStyle(.white)
            .lineLimit(1)
            .padding(.horizontal, Spacing.l)
            .frame(width: geometry.side, height: geometry.thickness)
            .background(album.mainColor)
            .overlay(Color.black.opacity(0.15))
            .rotationEffect(.degrees(90))
            .frame(width: geometry.thickness, height: geometry.side)
    }
}

/// Bends a flat face into place. SwiftUI animates the pose for us.
private struct FaceEffect: GeometryEffect {
    let geometry: ShelfGeometry
    let face: ShelfGeometry.Face
    var pose: ShelfGeometry.Pose

    var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, AnimatablePair<CGFloat, CGFloat>> {
        get {
            AnimatablePair(AnimatablePair(pose.x, pose.openness),
                           AnimatablePair(pose.scale, pose.slide))
        }
        set {
            pose = ShelfGeometry.Pose(x: newValue.first.first,
                                      openness: newValue.first.second,
                                      scale: newValue.second.first,
                                      slide: newValue.second.second)
        }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        geometry.transform(face: face, pose: pose, size: size)
            // Faces pointing away from you shrink to a dot too small to see.
            ?? ProjectionTransform(CGAffineTransform(translationX: geometry.width / 2,
                                                     y: geometry.side / 2)
                .scaledBy(x: 0.0001, y: 0.0001))
    }
}

#Preview {
    RecordShelf(albums: SampleData.albums) { _ in }
}
