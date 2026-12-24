import SwiftUI

/// Turns something round and round, like a record on a turntable. It takes a
/// moment to get up to speed, and glides to a stop.
struct Spinning<Content: View>: View {
    let isOn: Bool
    @ViewBuilder let content: Content

    @State private var motion = SpinMotion()
    /// Lets the screen rest once the record stands still.
    @State private var isResting = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var shouldSpin: Bool { isOn && !reduceMotion }

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: isResting)) { timeline in
            content.rotationEffect(.degrees(motion.angle(at: timeline.date)))
        }
        .task(id: shouldSpin) {
            motion.change(to: shouldSpin ? SpinMotion.fullSpeed : 0, at: .now)
            if shouldSpin {
                isResting = false
            } else {
                try? await Task.sleep(for: .seconds(SpinMotion.glide * 6))
                if !Task.isCancelled { isResting = true }
            }
        }
    }
}

/// Works out how far the record has turned.
struct SpinMotion {
    /// Degrees per second. A real record does 200, which is one turn in 1.8 seconds.
    static let fullSpeed = 120.0
    /// Seconds it takes to get close to a new speed.
    static let glide = 0.5

    private var startAngle = 0.0
    private var startSpeed = 0.0
    private var target = 0.0
    private var start = Date.now

    mutating func change(to speed: Double, at date: Date) {
        let angle = angle(at: date), current = self.speed(at: date)
        startAngle = angle.truncatingRemainder(dividingBy: 360)
        startSpeed = current
        target = speed
        start = date
    }

    func angle(at date: Date) -> Double {
        let time = max(date.timeIntervalSince(start), 0)
        let catchingUp = (startSpeed - target) * Self.glide * (1 - exp(-time / Self.glide))
        return startAngle + target * time + catchingUp
    }

    private func speed(at date: Date) -> Double {
        let time = max(date.timeIntervalSince(start), 0)
        return target + (startSpeed - target) * exp(-time / Self.glide)
    }
}
