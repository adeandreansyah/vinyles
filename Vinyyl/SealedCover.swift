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
            .overlay { PlasticWrap(album: album).opacity(0.5) }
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

/// A photo of real plastic, laid over the cover. Each album gets its own.
/// The photos are in Assets, named "plastic-1" to "plastic-12".
private struct PlasticWrap: View {
    let album: Album

    private static let photoCount = 12

    var body: some View {
        if let photo = UIImage(named: "plastic-\((album.id - 1) % Self.photoCount + 1)") {
            Color.clear
                .overlay {
                    Image(uiImage: photo)
                        .resizable()
                        .scaledToFill()
                }
                .clipped()
                .allowsHitTesting(false)
        }
    }
}

extension Color {
    /// The red pull tab.
    static let peelTab = Color(red: 0.925, green: 0.149, blue: 0.102)
}
