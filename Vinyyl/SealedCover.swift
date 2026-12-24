import SwiftUI

/// The cover with its plastic wrap. A sealed album also has a strip across it.
/// Drag the red tab to the right to peel the strip off.
struct SealedCover: View {
    let album: Album
    let colors: AlbumColors
    let isSealed: Bool
    let side: CGFloat
    let open: () -> Void

    /// How far your finger has pulled the tab.
    @GestureState(resetTransaction: Transaction(animation: .spring(duration: 0.4)))
    private var drag: CGFloat = 0
    /// Becomes the full width when the strip comes off.
    @State private var pulledOff: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var pull: CGFloat { max(drag, pulledOff) }

    var body: some View {
        CoverArt(album: album)
            .overlay { PlasticWrap().opacity(isSealed ? 0.8 : 0.4) }
            .overlay {
                if isSealed {
                    strip
                }
            }
            .frame(width: side, height: side)
            .clipShape(.rect(cornerRadius: Radius.small))
            .shadow(color: .black.opacity(0.08), radius: isSealed ? 6 : 4,
                    x: isSealed ? 4.5 : 3, y: isSealed ? -4.5 : -3)
            // Small ticks while peeling, and a firmer tap when it comes off.
            .sensoryFeedback(trigger: Int(pull / 24)) { (_: Int, _: Int) -> SensoryFeedback? in
                isSealed ? .selection : nil
            }
            .sensoryFeedback(.impact(weight: .medium), trigger: pulledOff)
            // VoiceOver gets one plain area, exactly the size of the cover.
            .accessibilityHidden(true)
            .overlay { voiceOverArea }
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
        PeelStrip(pull: pull, width: side, textColor: colors.bottom)
            .contentShape(.rect)
            .highPriorityGesture(
                DragGesture(minimumDistance: 4)
                    .updating($drag) { value, drag, _ in
                        drag = min(max(value.translation.width, 0), side)
                    }
                    .onEnded { value in
                        // Halfway is enough, and so is a quick flick.
                        let isFarEnough = value.translation.width > side * 0.5
                            || value.predictedEndTranslation.width > side
                        if isFarEnough { peelOff() }
                    }
            )
    }

    private func peelOff() {
        guard pulledOff == 0 else { return }
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.3)) {
            pulledOff = side
        } completion: {
            open()
        }
    }
}

/// The frosted strip. The part you have pulled loose folds back over the rest.
private struct PeelStrip: View {
    let pull: CGFloat
    let width: CGFloat
    let textColor: Color

    private static let height: CGFloat = 44
    private static let tabWidth: CGFloat = 29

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
            loosePart(length: pull + Self.tabWidth - fold)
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
            .background(.white.opacity(0.35))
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

/// Light catching on the plastic around the cover.
/// Add an image named "plastic" to Assets to use a photo of real plastic.
private struct PlasticWrap: View {
    // Start, bend and end of each glint (as a share of the cover), and how thick it is.
    private let glints: [(CGPoint, CGPoint, CGPoint, CGFloat, Double)] = [
        (CGPoint(x: 0.92, y: 0), CGPoint(x: 0.86, y: 0.14), CGPoint(x: 0.75, y: 0.24), 0.016, 0.85),
        (CGPoint(x: 0.86, y: 0.25), CGPoint(x: 0.79, y: 0.27), CGPoint(x: 0.70, y: 0.36), 0.010, 0.6),
        (CGPoint(x: 0.93, y: 0.23), CGPoint(x: 0.96, y: 0.27), CGPoint(x: 0.94, y: 0.33), 0.012, 0.6),
        (CGPoint(x: 0.60, y: 0.49), CGPoint(x: 0.80, y: 0.485), CGPoint(x: 1, y: 0.482), 0.003, 0.7),
        (CGPoint(x: 0.20, y: 0.77), CGPoint(x: 0.55, y: 0.768), CGPoint(x: 1, y: 0.765), 0.003, 0.6),
        (CGPoint(x: 0.98, y: 0.57), CGPoint(x: 0.95, y: 0.66), CGPoint(x: 0.88, y: 0.72), 0.006, 0.5),
        (CGPoint(x: 0.03, y: 0.83), CGPoint(x: 0.05, y: 0.92), CGPoint(x: 0.09, y: 1), 0.008, 0.6),
        (CGPoint(x: 0.09, y: 0.50), CGPoint(x: 0.10, y: 0.54), CGPoint(x: 0.09, y: 0.59), 0.004, 0.45),
        (CGPoint(x: 0.10, y: 0.63), CGPoint(x: 0.20, y: 0.60), CGPoint(x: 0.27, y: 0.52), 0.002, 0.3),
    ]

    var body: some View {
        if let image = UIImage(named: "plastic") {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
        } else {
            Canvas { context, size in
                for (start, bend, end, thickness, strength) in glints {
                    var line = Path()
                    line.move(to: scaled(start, size))
                    line.addQuadCurve(to: scaled(end, size), control: scaled(bend, size))
                    let width = thickness * size.width

                    // A soft halo with a sharp bright line inside.
                    var halo = context
                    halo.addFilter(.blur(radius: width * 2))
                    halo.stroke(line, with: .color(.white.opacity(strength * 0.6)), lineWidth: width * 2.5)
                    var core = context
                    core.addFilter(.blur(radius: width * 0.25))
                    core.stroke(line, with: .color(.white.opacity(strength)), lineWidth: width)
                }
            }
        }
    }

    private func scaled(_ point: CGPoint, _ size: CGSize) -> CGPoint {
        CGPoint(x: point.x * size.width, y: point.y * size.height)
    }
}

extension Color {
    /// The red pull tab.
    static let peelTab = Color(red: 0.925, green: 0.149, blue: 0.102)
}
