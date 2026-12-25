import MediaPlayer
import SwiftUI

/// What is on the turntable, and the buttons that control it.
///
/// Your songs play through the Music app, so they keep playing when you leave
/// Vinyyl, and the lock screen shows them. Made-up songs make no sound.
@MainActor
@Observable
final class Player {
    private(set) var nowPlaying: NowPlaying
    /// A message to show when a song can't be played.
    var problem: String?

    private unowned let library: MusicLibrary
    /// Only there for a real library.
    private let music: MPMusicPlayerController?
    private var observers: [NSObjectProtocol] = []
    /// While a song starts, Music briefly says "stopped". Ignore that.
    private var startingUntil = Date.distantPast

    init(library: MusicLibrary) {
        self.library = library
        let first = library.withSongs(library.albums[0])
        nowPlaying = NowPlaying(album: first, song: first.songs.first ?? .none)
        music = first.libraryID == nil ? nil : MPMusicPlayerController.systemMusicPlayer
        followMusic()
    }

    /// Puts a song on the turntable. It starts when you call `start`.
    func choose(_ song: Song, on album: Album) {
        nowPlaying = NowPlaying(album: album, song: song, isPlaying: true)
        guard let music, !album.isMadeUp else { return }
        startingUntil = .now + 4
        music.shuffleMode = .off
        music.repeatMode = .none
        if let albumID = album.libraryID {
            let items = LibraryReader.items(inAlbum: albumID)
            let queue = MPMusicPlayerMediaItemQueueDescriptor(itemCollection: MPMediaItemCollection(items: items))
            queue.startItem = items.first { $0.persistentID == song.libraryID }
            music.setQueue(with: queue)
        } else {
            // Not in your library. Your Apple Music subscription streams it.
            let queue = MPMusicPlayerStoreQueueDescriptor(storeIDs: album.songs.compactMap(\.storeID))
            queue.startItemID = song.storeID
            music.setQueue(with: queue)
        }
    }

    /// True if this is what the Music app has on.
    private static func isSame(_ song: Song, _ item: MPMediaItem) -> Bool {
        if let id = song.libraryID { return id == item.persistentID }
        // Apple sometimes swaps in the same song with another number.
        return song.storeID == item.playbackStoreID || Words.simple(song.title) == Words.simple(item.title ?? "")
    }

    /// Lowers the needle.
    func start() {
        guard let music, nowPlaying.isPlaying else { return }
        startingUntil = .now + 4
        let song = nowPlaying.song
        music.prepareToPlay { @Sendable [weak self] error in
            Task { @MainActor in
                guard let self, self.nowPlaying.song == song else { return }
                if error != nil {
                    self.startingUntil = .distantPast
                    self.nowPlaying.isPlaying = false
                    self.problem = "“\(song.title)” can't be played right now. Check your internet "
                        + "connection and your Apple Music subscription, then try again."
                } else if self.nowPlaying.isPlaying {
                    self.music?.play()
                    try? await Task.sleep(for: .seconds(4.5))
                    self.catchUp()
                }
            }
        }
    }

    func togglePlaying() {
        nowPlaying.isPlaying.toggle()
        guard let music else { return }
        guard nowPlaying.isPlaying else {
            startingUntil = .distantPast
            music.pause()
            return
        }
        if let item = music.nowPlayingItem, Self.isSame(nowPlaying.song, item) {
            startingUntil = .now + 2
            music.play()
        } else {
            // Nothing is lined up yet, or Music moved on to something else.
            choose(nowPlaying.song, on: nowPlaying.album)
            start()
        }
    }

    func next() { skip(1) }
    func previous() { skip(-1) }

    private func skip(_ step: Int) {
        // Like every player: "previous" first goes back to the start of the song.
        if step < 0, let music, music.currentPlaybackTime > 3 {
            music.skipToBeginning()
            return
        }
        let songs = nowPlaying.album.songs
        guard let index = songs.firstIndex(of: nowPlaying.song), songs.indices.contains(index + step) else { return }
        let wasPlaying = nowPlaying.isPlaying
        choose(songs[index + step], on: nowPlaying.album)
        if wasPlaying { start() } else { nowPlaying.isPlaying = false }
    }

    // MARK: Following the Music app

    /// Keeps the turntable right when a song ends, or when you use the lock screen.
    private func followMusic() {
        guard let music else { return }
        music.beginGeneratingPlaybackNotifications()
        let changes: [Notification.Name] = [.MPMusicPlayerControllerPlaybackStateDidChange,
                                            .MPMusicPlayerControllerNowPlayingItemDidChange]
        observers = changes.map { name in
            NotificationCenter.default.addObserver(forName: name, object: music, queue: .main) { [weak self] _ in
                Task { @MainActor in self?.catchUp() }
            }
        }
        catchUp()
    }

    /// Copies what the Music app is doing.
    func catchUp() {
        guard let music, Date.now > startingUntil else { return }
        guard let item = music.nowPlayingItem else {
            nowPlaying.isPlaying = false
            return
        }
        let id = item.persistentID
        if let song = nowPlaying.album.songs.first(where: { Self.isSame($0, item) }) {
            nowPlaying.song = song
        } else if let album = library.album(withLibraryID: item.albumPersistentID),
                  let song = album.songs.first(where: { $0.libraryID == id }) {
            nowPlaying = NowPlaying(album: album, song: song)
        } else {
            // Something that isn't in your library.
            nowPlaying.isPlaying = false
            return
        }
        nowPlaying.isPlaying = music.playbackState == .playing
    }
}
