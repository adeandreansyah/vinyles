import SwiftUI

/// The rounded panel at the bottom with your shelves.
struct ShelfSheet: View {
    let shelves: [Shelf]
    @Environment(\.dynamicTypeSize) private var textSize

    private var columns: [GridItem] {
        // One column when the text is very large, so names have room.
        let count = textSize.isAccessibilitySize ? 1 : 2
        return Array(repeating: GridItem(.flexible(), spacing: Spacing.xl, alignment: .top),
                     count: count)
    }

    var body: some View {
        VStack(spacing: Spacing.l) {
            Capsule()
                .fill(Color.primary.opacity(0.1))
                .frame(width: 36, height: 4)
                .accessibilityHidden(true)

            LazyVGrid(columns: columns, spacing: Spacing.xxl) {
                ForEach(shelves) { ShelfCard(shelf: $0) }
            }
            .padding(.horizontal, Spacing.xl)
        }
        .padding(.top, Spacing.s)
        .padding(.bottom, Spacing.xl)
        .background {
            UnevenRoundedRectangle(topLeadingRadius: Radius.large, topTrailingRadius: Radius.large)
                .fill(Color(.systemBackground))
        }
    }
}

/// A stack of covers that fades into the shelf's name.
private struct ShelfCard: View {
    let shelf: Shelf

    var body: some View {
        VStack(spacing: -Spacing.l) {
            Color.clear
                .aspectRatio(1.3, contentMode: .fit)
                .overlay(alignment: .top) {
                    ZStack(alignment: .top) {
                        ForEach(Array(shelf.covers.enumerated()), id: \.offset) { index, album in
                            CoverArt(album: album, showsTitle: false)
                                .clipShape(.rect(cornerRadius: Radius.small))
                                .padding(.top, CGFloat(index) * Spacing.m)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true) // Keep covers full width.
                }
                .clipped()
                .mask {
                    LinearGradient(stops: [.init(color: .black, location: 0.7),
                                           .init(color: .clear, location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                }
                .accessibilityHidden(true)

            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(shelf.name).style(.title)
                    Text("\(shelf.albumCount) Albums").style(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "person.crop.circle.fill")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, Spacing.xs)
        }
        .accessibilityElement(children: .combine)
    }
}
