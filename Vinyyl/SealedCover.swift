import SwiftUI

/// The cover. A sealed album is wrapped in plastic, with a strip across it.
/// Drag the red tab to the right to tear the plastic off.
struct SealedCover: View {
    let album: Album
    let colors: AlbumColors
    let isSealed: Bool
    let side: CGFloat
    let open: () -> Void

    /// How far the tab has been pulled. It only grows: plastic can't un-tear.
    @State private var pull: CGFloat = 0
    /// Where your finger went down, and how far the tab was pulled by then.
    @State private var grab: (start: CGPoint, pull: CGFloat)?
    @State private var isComingOff = false
    @State private var sound = TearSound()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        CoverArt(album: album, size: .large)
            .overlay {
                if isSealed {
                    PlasticWrap(album: album, isOnWhite: colors.isWhite, progress: pull / side)
                }
            }
            .overlay {
                if isSealed {
                    strip
                }
            }
            .frame(width: side, height: side)
            .clipShape(.rect(cornerRadius: Radius.small))
            // A thin edge, so a white cover doesn't disappear on its white page.
            .overlay {
                if colors.isWhite {
                    RoundedRectangle(cornerRadius: Radius.small).strokeBorder(.black.opacity(0.1), lineWidth: 0.5)
                }
            }
            .shadow(color: .black.opacity(0.08), radius: isSealed ? 6 : 4,
                    x: isSealed ? 4.5 : 3, y: isSealed ? -4.5 : -3)
            // A small tap for each thread that snaps, and a firm one at the end.
            .sensoryFeedback(.impact(weight: .light, intensity: 0.6), trigger: snappedThreads)
            .sensoryFeedback(.impact(weight: .heavy), trigger: isComingOff)
            .onAppear { if isSealed { sound.prepare() } }
            .onDisappear { sound.stop() }
            // VoiceOver gets one plain area, exactly the size of the cover.
            .accessibilityHidden(true)
            .overlay { voiceOverArea }
    }

    /// Stops counting at the end, so the firm tap stands on its own.
    private var snappedThreads: Int {
        isComingOff ? 0 : PlasticTear(progress: pull / side).snappedThreads
    }

    private var voiceOverArea: some View {
        Color.clear
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityLabel(isSealed ? "Peel to open the album" : "Cover of \(album.title)")
            .accessibilityAddTraits(isSealed ? .isButton : .isImage)
            .accessibilityAction { if isSealed { peelOff() } }
    }

    private var strip: some View {
        PeelStrip(pull: pull, width: side, textColor: colors.textOnWhite, isOnWhite: colors.isWhite)
            .contentShape(.rect)
            .highPriorityGesture(
                DragGesture(minimumDistance: 4)
                    .onChanged { value in tear(value) }
                    .onEnded { value in
                        grab = nil
                        // Letting go keeps the tear where it is. A quick flick,
                        // or being nearly there, takes the rest off.
                        let flick = value.predictedEndTranslation.width - value.translation.width
                        if pull > side * 0.8 || (flick > side * 0.4 && pull > side * 0.2) { peelOff() }
                    }
            )
    }

    private func tear(_ value: DragGesture.Value) {
        guard !isComingOff else { return }
        let from: CGFloat
        if let grab, grab.start == value.startLocation {
            from = grab.pull
        } else {
            from = pull
            grab = (value.startLocation, pull)
        }
        pull = min(max(pull, from + value.translation.width), side)
        sound.tear(to: pull / side)
        // Your finger is about to run out of screen.
        if pull > side * 0.92 { peelOff() }
    }

    private func peelOff() {
        guard !isComingOff else { return }
        isComingOff = true
        sound.tearOff()
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.55)) {
            pull = side * PlasticTear.gone
        } completion: {
            open()
        }
    }
}

/// The frosted strip. The part you have pulled loose folds back over the rest.
private struct PeelStrip: View, Animatable {
    var pull: CGFloat
    let width: CGFloat
    let textColor: Color
    let isOnWhite: Bool

    private static let height: CGFloat = 44
    private static let tabWidth: CGFloat = 29

    /// Lets SwiftUI draw every step in between while the strip comes off.
    var animatableData: CGFloat {
        get { pull }
        set { pull = newValue }
    }

    var body: some View {
        // Like real tape, the fold starts at half the distance of the tab,
        // and catches up as the last bit comes off.
        let progress = pull / width
        let fold = pull * (0.5 + 0.5 * progress)

        ZStack(alignment: .leading) {
            stuckPart
                .mask(alignment: .trailing) {
                    Rectangle().frame(width: max(0, width - fold))
                }
            loosePart(length: max(0, pull + Self.tabWidth - fold))
                .offset(x: fold)
        }
        .frame(width: width, height: Self.height, alignment: .leading)
    }

    private var stuckPart: some View {
        Text("Peel to open the album")
            .style(.bodyStrong)
            .foregroundStyle(textColor)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .padding(.horizontal, Self.tabWidth + Spacing.s)
            .frame(width: width, height: Self.height)
            .background(isOnWhite ? Color.black.opacity(0.08) : .white.opacity(0.35))
            .background(.ultraThinMaterial)
            .environment(\.colorScheme, .light)
    }

    /// The back of the strip, with the red tab at its end.
    private func loosePart(length: CGFloat) -> some View {
        LinearGradient(colors: [Color(white: 0.78), Color(white: 0.96)],
                       startPoint: .leading, endPoint: .trailing)
            .frame(width: length, height: Self.height)
            .overlay(alignment: .trailing) {
                Image("peel-arrow")
                    .foregroundStyle(.white)
                    .frame(width: Self.tabWidth, height: Self.height)
                    .background(Color.peelTab)
                    .clipShape(.rect(bottomTrailingRadius: 6, topTrailingRadius: 6))
            }
            .clipShape(.rect(bottomTrailingRadius: 6, topTrailingRadius: 6))
            .shadow(color: .black.opacity(pull > 0 ? 0.25 : 0), radius: 5, x: 2)
    }
}

/// A photo of real plastic over the cover, torn open as far as `progress`.
/// The photos are in Assets, named "plastic-1" to "plastic-12".
private struct PlasticWrap: View, Animatable {
    let album: Album
    let isOnWhite: Bool
    var progress: CGFloat

    private static let photoCount = 12

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        let photo = UIImage(named: "plastic-\(Int((album.id - 1).magnitude % UInt(Self.photoCount)) + 1)")
        Canvas { context, size in
            let drawing = PlasticDrawing(tear: PlasticTear(progress: progress), side: size.width, isOnWhite: isOnWhite)
            // The last scraps fade as they slip off.
            context.opacity = Double(min(max((PlasticTear.gone - progress) / 0.6, 0), 1))
            drawing.drawPlastic(photo, in: context)
            if progress > 0 {
                drawing.drawTornEdges(in: context)
            }
        }
        .allowsHitTesting(false)
    }
}

/// Paints the plastic. The shapes come from `PlasticTear`.
private struct PlasticDrawing {
    let tear: PlasticTear
    let side: CGFloat
    /// White light can't be seen on a white cover, so there the folds are shadows.
    let isOnWhite: Bool

    private func light(_ strength: Double) -> GraphicsContext.Shading {
        .color(isOnWhite ? .black.opacity(strength * 0.4) : .white.opacity(strength))
    }

    /// The plastic that is still on the cover.
    func drawPlastic(_ photo: UIImage?, in context: GraphicsContext) {
        let cover = CGRect(x: 0, y: 0, width: side, height: side)
        var plastic = context
        plastic.clip(to: remaining(in: cover))

        if let photo {
            let width = side * photo.size.width / photo.size.height
            var picture = plastic
            picture.opacity *= isOnWhite ? 0.3 : 0.5
            if isOnWhite { picture.addFilter(.colorInvert()) }
            picture.draw(Image(uiImage: photo),
                         in: CGRect(x: (side - width) / 2, y: 0, width: width, height: side))
        }
        guard tear.progress > 0 else { return }

        // A light haze, so the bare cover stands out next to it.
        plastic.fill(Path(cover), with: light(0.07 * min(tear.progress * 8, 1)))
        for crease in tear.creases() {
            stroke(crease, in: plastic)
        }
        drawRolledEdges(in: plastic)
        for pleat in tear.pleats() {
            plastic.fill(path(pleat.points), with: light(pleat.opacity))
        }
    }

    /// The edges themselves, and what still hangs between them.
    func drawTornEdges(in context: GraphicsContext) {
        for film in tear.films() {
            context.fill(path(film.points), with: light(film.opacity))
        }
        for line in tear.edgeLights() + tear.threads() {
            stroke(line, in: context)
        }
    }

    /// Soft light where the plastic is stretched along the tear.
    private func drawRolledEdges(in context: GraphicsContext) {
        for isUpper in [true, false] {
            let edge = path(tear.edge(isUpper: isUpper))
            for (width, blur) in [(22.0, 9.0), (6.0, 2.5)] {
                var soft = context
                soft.addFilter(.blur(radius: blur / 2))
                soft.stroke(edge, with: light(0.3), lineWidth: width)
            }
        }
    }

    private func remaining(in cover: CGRect) -> Path {
        let upper = tear.edge(isUpper: true), lower = tear.edge(isUpper: false)
        guard !upper.isEmpty else { return Path(cover) }
        let corners = [CGPoint(x: 0, y: 1), CGPoint(x: 1, y: 1), CGPoint(x: 1, y: 0)]
        var shape = path([CGPoint.zero] + upper + lower.reversed() + corners)
        shape.closeSubpath()
        return shape
    }

    private func stroke(_ line: PlasticTear.Line, in context: GraphicsContext) {
        context.stroke(path(line.points), with: light(line.opacity), lineWidth: line.width)
    }

    /// Turns shares of the cover into points on screen.
    private func path(_ points: [CGPoint]) -> Path {
        var path = Path()
        path.addLines(points.map { CGPoint(x: $0.x * side, y: $0.y * side) })
        return path
    }
}

extension Color {
    /// The red pull tab.
    static let peelTab = Color(red: 0.925, green: 0.149, blue: 0.102)
}
