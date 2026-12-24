import SwiftUI

/// The record, its glow, and the player controls.
struct Turntable: View {
    let player: Player

    private var album: Album { player.nowPlaying.album }

    var body: some View {
        VStack(spacing: 0) {
            HalfRecord(album: album, isSpinning: player.nowPlaying.isPlaying)
                .zIndex(1) // The record sits in front of the player panel.
            PlayerBar(player: player)
                .background {
                    UnevenRoundedRectangle(topLeadingRadius: Radius.large,
                                           topTrailingRadius: Radius.large)
                        .fill(.ultraThinMaterial)
                        // Reaches up behind the record and down behind the shelves.
                        .padding(.top, -Spacing.l)
                        .padding(.bottom, -Radius.large)
                }
        }
        .background { glow }
    }

    /// The glow is the same record, blurred. Figma's 150 is about 75 here.
    private var glow: some View {
        GeometryReader { proxy in
            let size = proxy.size.width * HalfRecord.slotShare - Spacing.l * 2
            RecordDisc(album: album)
                .frame(width: size, height: size)
                .blur(radius: 75)
                .position(x: proxy.size.width / 2, y: size / 2)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The top half of the record, standing in its slot.
private struct HalfRecord: View {
    /// How much of the screen's width the slot takes up.
    static let slotShare: CGFloat = 0.73

    let album: Album
    let isSpinning: Bool

    var body: some View {
        VStack(spacing: 0) {
            Color.clear
                .aspectRatio(2, contentMode: .fit) // Twice as wide as tall: half a circle.
                .overlay {
                    GeometryReader { proxy in
                        RecordDisc(album: album, isSpinning: isSpinning)
                            .frame(width: proxy.size.width, height: proxy.size.width)
                    }
                }
                .clipped()
                .padding(.horizontal, Spacing.l)

            Capsule()
                .fill(Color.ledge)
                .frame(height: 8)
        }
        .containerRelativeFrame(.horizontal) { width, _ in width * Self.slotShare }
        .allowsHitTesting(false) // The hidden lower half must not block the buttons.
        .accessibilityHidden(true)
    }
}

/// A full record seen from above.
struct RecordDisc: View {
    let album: Album
    /// Leave this out for a record that never spins.
    var isSpinning: Bool?

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size.width
            if album.libraryID == nil, let image = UIImage(named: album.vinylImageName) {
                turning {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: size, height: size)
                        .clipShape(.circle)
                }
            } else {
                ZStack {
                    turning {
                        ZStack {
                            surface
                            streaks
                            label(size: size * 0.34)
                        }
                    }
                    // Rings look the same from every side, and the lamp stays
                    // where it is, so these don't turn.
                    Group {
                        grooves
                        shine
                    }
                    .mask { labelHole }
                }
                .clipShape(.circle)
                .overlay { Circle().strokeBorder(.white, lineWidth: 3) }
                // White vinyl on a white page still needs an edge.
                .overlay { Circle().strokeBorder(.black.opacity(0.08), lineWidth: 0.5) }
            }
        }
    }

    /// Makes one flat picture of the parts that turn. So they always move together,
    /// and there is less to draw.
    @ViewBuilder
    private func turning(@ViewBuilder _ face: () -> some View) -> some View {
        let flat = face().drawingGroup()
        if let isSpinning {
            Spinning(isOn: isSpinning) { flat }
        } else {
            flat
        }
    }

    @ViewBuilder
    private var surface: some View {
        switch album.vinyl {
        case .coverColor: album.mainColor
        case .pinkMarble: PinkMarble()
        }
    }

    /// Faint marks that turn with the record, so you can see it move.
    private var streaks: some View {
        let mark = Color.white.opacity(album.vinyl == .pinkMarble ? 0 : 0.13)
        return AngularGradient(stops: [
            .init(color: .clear, location: 0.05), .init(color: mark, location: 0.09),
            .init(color: .clear, location: 0.16), .init(color: .clear, location: 0.36),
            .init(color: mark, location: 0.39), .init(color: .clear, location: 0.43),
            .init(color: .clear, location: 0.66), .init(color: mark, location: 0.73),
            .init(color: .clear, location: 0.78),
        ], center: .center)
    }

    /// Everything but the label in the middle.
    private var labelHole: some View {
        GeometryReader { proxy in
            Circle().strokeBorder(.black, lineWidth: proxy.size.width * 0.33)
        }
    }

    private var grooves: some View {
        Canvas { context, size in
            // Dark lines show on light vinyl, light lines on dark vinyl.
            let isMarble = album.vinyl == .pinkMarble
            for step in 0..<16 {
                let inset = size.width * (0.03 + 0.018 * CGFloat(step))
                let ring = CGRect(origin: .zero, size: size).insetBy(dx: inset, dy: inset)
                let line = Path(ellipseIn: ring)
                context.stroke(line, with: .color(.white.opacity(isMarble ? 0.18 : 0.14)), lineWidth: 0.5)
                if !isMarble {
                    let shadow = Path(ellipseIn: ring.insetBy(dx: 0.75, dy: 0.75))
                    context.stroke(shadow, with: .color(.black.opacity(0.2)), lineWidth: 0.75)
                }
            }
        }
    }

    /// Two soft wedges of light, like a lamp reflecting on the record.
    private var shine: some View {
        let strength = album.vinyl == .pinkMarble ? 0.6 : 0.4
        return AngularGradient(stops: [
            .init(color: .clear, location: 0.00),
            .init(color: .clear, location: 0.48),
            .init(color: .white.opacity(strength), location: 0.53),
            .init(color: .clear, location: 0.58),
            .init(color: .clear, location: 0.88),
            .init(color: .white.opacity(strength * 0.5), location: 0.92),
            .init(color: .clear, location: 0.96),
            .init(color: .clear, location: 1.00),
        ], center: .center)
    }

    /// The small circle in the middle shows the album cover.
    private func label(size: CGFloat) -> some View {
        CoverArt(album: album, showsTitle: false)
            .frame(width: size, height: size)
            .clipShape(.circle)
            .overlay { Circle().inset(by: size * 0.08).stroke(.white.opacity(0.4), lineWidth: 0.5) }
            // Keeps the label visible when it has the same color as the vinyl.
            .overlay { Circle().stroke(.black.opacity(0.25), lineWidth: 1) }
            .overlay { Circle().fill(.black.opacity(0.75)).frame(width: size * 0.09) }
    }
}

/// The special pink vinyl: soft pinks with darker streaks.
private struct PinkMarble: View {
    private let light = Color(red: 0.97, green: 0.78, blue: 0.86)
    private let mid = Color(red: 0.93, green: 0.62, blue: 0.75)
    private let dark = Color(red: 0.82, green: 0.32, blue: 0.60)

    // x, y, width, height (as a share of the record) and angle.
    private let streaks: [(CGFloat, CGFloat, CGFloat, CGFloat, Double)] = [
        (0.52, 0.07, 0.07, 0.16, 12), (0.38, 0.12, 0.18, 0.04, -35),
        (0.70, 0.18, 0.20, 0.03, 40), (0.72, 0.32, 0.10, 0.05, 30),
        (0.24, 0.26, 0.22, 0.03, -50), (0.88, 0.44, 0.04, 0.14, -15),
        (0.30, 0.42, 0.10, 0.03, 20), (0.60, 0.24, 0.03, 0.12, 60),
        (0.20, 0.66, 0.20, 0.04, 50), (0.48, 0.84, 0.22, 0.04, 10),
        (0.76, 0.72, 0.18, 0.05, -45), (0.62, 0.93, 0.12, 0.03, -10),
    ]

    var body: some View {
        MeshGradient(
            width: 4, height: 4,
            points: [
                [0, 0], [0.35, 0], [0.7, 0], [1, 0],
                [0, 0.3], [0.28, 0.38], [0.74, 0.24], [1, 0.36],
                [0, 0.7], [0.38, 0.62], [0.62, 0.74], [1, 0.64],
                [0, 1], [0.3, 1], [0.68, 1], [1, 1],
            ],
            colors: [
                mid, light, dark, mid,
                light, mid, light, mid,
                mid, light, mid, light,
                light, mid, light, mid,
            ]
        )
        .overlay {
            Canvas { context, size in
                context.addFilter(.blur(radius: size.width * 0.012))
                for (x, y, width, height, angle) in streaks {
                    var streak = context
                    streak.translateBy(x: x * size.width, y: y * size.height)
                    streak.rotate(by: .degrees(angle))
                    let box = CGRect(x: -width * size.width / 2, y: -height * size.height / 2,
                                     width: width * size.width, height: height * size.height)
                    streak.fill(Path(ellipseIn: box), with: .color(dark.opacity(0.45)))
                }
            }
        }
    }
}

/// Song, artist and buttons.
struct PlayerBar: View {
    let player: Player
    @Environment(\.dynamicTypeSize) private var textSize

    private var nowPlaying: NowPlaying { player.nowPlaying }

    var body: some View {
        // With very large text, the buttons move below the song title.
        let layout = textSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.m))
            : AnyLayout(HStackLayout(spacing: Spacing.m))

        layout {
            HStack(spacing: Spacing.m) {
                CoverArt(album: nowPlaying.album, showsTitle: false)
                    .frame(width: 36, height: 36)
                    .clipShape(.rect(cornerRadius: Radius.small))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(nowPlaying.song.title).style(.title).lineLimit(2)
                    Text(nowPlaying.album.artist).style(.caption).lineLimit(1)
                        .foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 0) {
                controlButton("Previous song", symbol: "backward.end.fill", font: .body) {
                    player.previous()
                }
                controlButton(nowPlaying.isPlaying ? "Pause" : "Play",
                              symbol: nowPlaying.isPlaying ? "pause.fill" : "play.fill", font: .title2) {
                    player.togglePlaying()
                }
                controlButton("Next song", symbol: "forward.end.fill", font: .body) {
                    player.next()
                }
            }
        }
        .padding(.leading, Spacing.xl)
        .padding(.trailing, Spacing.m)
        .padding(.vertical, Spacing.m)
    }

    private func controlButton(_ name: String, symbol: String, font: Font,
                               action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(font)
                .frame(minWidth: 44, minHeight: 44) // Apple's minimum size for a tap.
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
    }
}
