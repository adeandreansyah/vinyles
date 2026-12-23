import SwiftUI

/// The floating bar. Only Home exists for now, so the other buttons do nothing yet.
struct BottomBar: View {
    var body: some View {
        HStack {
            HStack(spacing: Spacing.xs) {
                Button {} label: {
                    HStack(spacing: Spacing.s) {
                        Image(systemName: "house")
                        Text("Home").style(.caption)
                    }
                    .padding(.horizontal, Spacing.m)
                    .frame(minHeight: 44)
                    .background(Color.primary.opacity(0.08), in: .capsule)
                    .contentShape(.capsule)
                }
                .accessibilityAddTraits(.isSelected)

                iconButton("Collection", symbol: "square.stack")
                iconButton("Profile", symbol: "person.crop.circle.fill")
            }
            .padding(Spacing.xs)
            .glassBackground(in: Capsule())

            Spacer()

            iconButton("Search", symbol: "magnifyingglass")
                .padding(Spacing.xs)
                .glassBackground(in: Circle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, Spacing.l)
        .padding(.bottom, Spacing.s)
        // Like Apple's own tab bar, it stops growing so it never fills the screen.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    private func iconButton(_ name: String, symbol: String) -> some View {
        Button {} label: {
            Image(systemName: symbol)
                .font(.body)
                .frame(width: 44, height: 44)
                .contentShape(.circle)
        }
        .accessibilityLabel(name)
        .accessibilityShowsLargeContentViewer {
            Label(name, systemImage: symbol)
        }
    }
}
