import SwiftUI

/// Decides what to show first: your music, or how to connect it.
struct RootScreen: View {
    @State private var library = MusicLibrary()
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL

    var body: some View {
        content
            .task { await library.refresh() }
            .onChange(of: scenePhase) { _, phase in
                guard phase == .active else { return }
                library.player?.catchUp()
                Task { await library.refresh() }
            }
    }

    @ViewBuilder
    private var content: some View {
        if let player = library.player, !library.albums.isEmpty {
            HomeScreen(library: library, player: player)
        } else {
            switch library.state {
            case .loading:
                ProgressView("Getting your albums")
            case .needsPermission:
                message("Your records are waiting", symbol: "opticaldisc",
                        text: "Vinyyl shows the albums in your Apple Music library and plays them.",
                        button: "Connect Apple Music") {
                    Task { await library.askForPermission() }
                }
            case .denied:
                message("Vinyyl can't see your music", symbol: "lock",
                        text: "In Settings, turn on Media & Apple Music for Vinyyl.",
                        button: "Open Settings") {
                    if let settings = URL(string: UIApplication.openSettingsURLString) { openURL(settings) }
                }
            case .ready:
                message("No albums yet", symbol: "square.stack",
                        text: "Add an album to your library in the Music app, then come back. "
                            + "If you already have albums, turn on Sync Library in Settings, under Music.",
                        button: "Try Again") {
                    Task { await library.refresh() }
                }
            }
        }
    }

    private func message(_ title: String, symbol: String, text: String, button: String,
                         action: @escaping () -> Void) -> some View {
        ContentUnavailableView {
            Label(title, systemImage: symbol)
        } description: {
            Text(text)
        } actions: {
            Button(button, action: action)
                .buttonStyle(.borderedProminent)
        }
    }
}
