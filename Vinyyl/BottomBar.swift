import SwiftUI

/// The floating bar. The search button grows into a search field, and the other
/// buttons make room for it. Collection and Profile do nothing yet.
struct BottomBar: View {
    @Bindable var search: SearchModel
    @FocusState private var isTyping: Bool

    var body: some View {
        HStack(spacing: Spacing.s) {
            pages
            if !search.isOpen { Spacer(minLength: 0) }
            searchField
        }
        .buttonStyle(.plain)
        .padding(.horizontal, Spacing.l)
        .padding(.bottom, Spacing.s)
        // Like Apple's own tab bar, it stops growing so it never fills the screen.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    private var pages: some View {
        HStack(spacing: Spacing.xs) {
            Button {
                isTyping = false
                move { search.close() }
            } label: {
                HStack(spacing: Spacing.s) {
                    Image(systemName: "house")
                    if !search.isOpen {
                        Text("Home").style(.caption)
                            .fixedSize()
                            .transition(.opacity)
                    }
                }
                .padding(.horizontal, search.isOpen ? 0 : Spacing.m)
                .frame(minWidth: 44, minHeight: 44)
                .background(Color.primary.opacity(search.isOpen ? 0 : 0.08), in: .capsule)
                .contentShape(.capsule)
            }
            .accessibilityLabel("Home")
            .accessibilityAddTraits(search.isOpen ? [] : .isSelected)

            if !search.isOpen {
                iconButton("Collection", symbol: "square.stack") {}
                    .transition(.opacity)
                iconButton("Profile", symbol: "person.crop.circle.fill") {}
                    .transition(.opacity)
            }
        }
        .padding(Spacing.xs)
        .glassBackground(in: Capsule())
    }

    private var searchField: some View {
        HStack(spacing: 0) {
            iconButton("Search", symbol: "magnifyingglass") {
                if search.isOpen { isTyping = true } else { move { search.open() } }
            }
            if search.isOpen {
                TextField("Albums, artists, songs", text: $search.text)
                    .font(TextStyle.body.font)
                    .focused($isTyping)
                    .submitLabel(.search)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .onSubmit { search.submit() }
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .onAppear {
                        guard search.wantsKeyboard else { return }
                        search.wantsKeyboard = false
                        isTyping = true
                    }
                    .transition(.opacity)
                if !search.text.isEmpty {
                    iconButton("Clear text", symbol: "xmark.circle.fill") {
                        search.text = ""
                        isTyping = true
                    }
                    .foregroundStyle(.secondary)
                    .transition(.opacity)
                }
            }
        }
        .padding(Spacing.xs)
        .glassBackground(in: Capsule())
        .onChange(of: search.timesQuiet) { _, _ in isTyping = false }
    }

    private func move(_ change: () -> Void) {
        withAnimation(.smooth(duration: 0.4), change)
    }

    private func iconButton(_ name: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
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
