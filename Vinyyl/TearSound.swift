import AVFoundation

/// The sound of tearing plastic. It is built from short crackles, so it
/// follows your finger: slow pulls crackle now and then, fast pulls rip.
///
/// It stays quiet in Silent Mode, and does not stop music that is playing.
final class TearSound {
    /// How far the tab moves between two crackles, as a share of the cover.
    private static let step: CGFloat = 0.018
    private static let crackleCount = 8

    // Sound work happens on its own queue, so it never slows the animation.
    private let queue = DispatchQueue(label: "tear-sound", qos: .userInteractive)
    private lazy var engine = AVAudioEngine()
    private lazy var players = (0..<5).map { _ in AVAudioPlayerNode() }
    private var crackles: [AVAudioPCMBuffer] = []
    private var ending: AVAudioPCMBuffer?
    private var nextPlayer = 0
    private var lastCrackle = -1

    private var lastProgress: CGFloat = 0
    private var lastTime = Date.distantPast

    /// Loads the sounds, so the first crackle is not late.
    func prepare() {
        queue.async { [self] in
            guard crackles.isEmpty else { return }
            crackles = (1...Self.crackleCount).compactMap { Self.load("tear-\($0)") }
            ending = Self.load("tear-off")
            guard let format = crackles.first?.format else { return }
            for player in players {
                engine.attach(player)
                engine.connect(player, to: engine.mainMixerNode, format: format)
            }
            start()
        }
    }

    /// Call this while the tab moves. `progress` is 0 to 1.
    func tear(to progress: CGFloat) {
        let distance = progress - lastProgress
        guard distance >= Self.step else { return }
        let time = Date()
        let speed = distance / max(time.timeIntervalSince(lastTime), 0.01)
        lastProgress = progress
        lastTime = time
        // Faster is louder, with a little chance in it.
        let volume = Float(min(0.25 + speed * 0.25, 0.8)) * .random(in: 0.7...1)
        queue.async { [self] in
            guard crackles.count > 1 else { return }
            var index = Int.random(in: 0..<crackles.count)
            if index == lastCrackle { index = (index + 1) % crackles.count }
            lastCrackle = index
            play(crackles[index], volume: volume)
        }
    }

    /// The last rip, when the plastic comes off.
    func tearOff() {
        queue.async { [self] in
            if let ending { play(ending, volume: 0.9) }
        }
        queue.asyncAfter(deadline: .now() + 1.5) { [self] in engine.stop() }
    }

    func stop() {
        queue.async { [self] in
            // Nothing to stop if the sounds were never needed.
            if !crackles.isEmpty { engine.stop() }
        }
    }

    private func play(_ sound: AVAudioPCMBuffer, volume: Float) {
        guard start() else { return }
        let player = players[nextPlayer]
        nextPlayer = (nextPlayer + 1) % players.count
        player.volume = volume
        player.scheduleBuffer(sound, at: nil, options: .interrupts)
        player.play()
    }

    /// Also starts the sound again after a phone call or new headphones.
    @discardableResult
    private func start() -> Bool {
        if engine.isRunning { return true }
        do {
            try AVAudioSession.sharedInstance().setCategory(.ambient)
            try engine.start()
            return true
        } catch {
            return false // No sound, but peeling still works.
        }
    }

    private static func load(_ name: String) -> AVAudioPCMBuffer? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "wav"),
              let file = try? AVAudioFile(forReading: url),
              let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat,
                                            frameCapacity: AVAudioFrameCount(file.length)),
              (try? file.read(into: buffer)) != nil else { return nil }
        return buffer
    }
}
