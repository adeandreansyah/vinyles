import Foundation

/// The maths of the tear in the plastic: where its edges are, which threads
/// still hold, and which way the plastic creases.
///
/// Everything is a share of the cover: 0 is the left or top, 1 the right or
/// bottom. The "random" numbers are always the same, so the plastic tears the
/// same way whether you pull slowly or fast.
struct PlasticTear {
    /// How far the tear has come. 0 is untouched, 1 is the right side of the
    /// cover, and at `gone` nothing is left.
    let progress: CGFloat

    static let gone: CGFloat = 2.1
    private static let threadCount = 70
    private static let creaseCount = 150
    private static let pleatCount = 80

    struct Line {
        var points: [CGPoint]
        /// In points on screen.
        var width: CGFloat
        var opacity: Double
    }

    // MARK: Edges

    /// The torn edge above or below the strip, from the left to the tip.
    func edge(isUpper: Bool) -> [CGPoint] {
        let end = min(progress, 1)
        guard end > 0 else { return [] }
        let steps = 110
        return (0...steps).map { step in
            let x = end * CGFloat(step) / CGFloat(steps)
            return CGPoint(x: x, y: edgeY(at: x, isUpper: isUpper))
        }
    }

    private func edgeY(at x: CGFloat, isUpper: Bool) -> CGFloat {
        let distance = max(progress - x, 0)
        // The strip takes its own width along, then the tear opens further.
        let strip = 0.055 * min(distance / 0.04, 1)
        let reach: CGFloat = isUpper ? 0.85 : 1
        let share = pow(min(distance / reach, 1), isUpper ? 1.15 : 1.3)
        let opening = strip + 0.52 * share

        // Big bites and small nicks, smaller near the tip.
        let seed = isUpper ? 1 : 2
        let jagged = Self.bumps(x * 9, seed) * 0.6 + Self.bumps(x * 31, seed + 10) * 0.28
            + Self.bumps(x * 85, seed + 20) * 0.12
        let bite = (jagged - 0.5) * min(opening * 0.6, 0.12)
        return 0.5 + (isUpper ? -1 : 1) * max(opening + bite, 0)
    }

    /// Light on the torn edges. Bright where the plastic is rolled up, dim elsewhere.
    func edgeLights() -> [Line] {
        [true, false].flatMap { isUpper -> [Line] in
            let points = edge(isUpper: isUpper)
            return stride(from: 0, to: max(points.count - 1, 0), by: 2).map { first in
                // Tied to a place on the cover, so it does not flicker.
                let spot = Int(points[first].x * 45) + (isUpper ? 0 : 500)
                let shine = Self.random(spot, 41)
                return Line(points: Array(points[first..<min(first + 3, points.count)]),
                            width: 0.5 + 1.8 * shine * shine, opacity: Double(0.2 + 0.7 * shine))
            }
        }
    }

    /// Short pleats that run from the torn edges into the plastic.
    func pleats() -> [Line] {
        (0..<Self.pleatCount).compactMap { index in
            let x = Self.random(index, 51)
            guard x < min(progress, 1) else { return nil }
            let isUpper = index.isMultiple(of: 2)
            let start = CGPoint(x: x, y: edgeY(at: x, isUpper: isUpper))
            let length = (0.03 + 0.17 * Self.random(index, 52)) * min((progress - x) * 8, 1)
            let end = CGPoint(x: x - length * (0.9 - 1.1 * Self.random(index, 53)),
                              y: start.y + (isUpper ? -length : length))
            // A thin wedge, wide at the edge and sharp at the end.
            let half = 0.001 + 0.004 * Self.random(index, 54)
            let wedge = [CGPoint(x: start.x - half, y: start.y), end, CGPoint(x: start.x + half, y: start.y)]
            return Line(points: wedge, width: 0,
                        opacity: Double(0.15 + 0.4 * Self.random(index, 55)))
        }
    }

    // MARK: Threads

    /// Stretched threads across the gap. Each one thins out, snaps, and
    /// shrinks back to both edges.
    func threads() -> [Line] {
        (0..<Self.threadCount).flatMap { index -> [Line] in
            let start = Self.threadStart(index)
            let distance = progress - start
            guard distance > 0.01 else { return [] }
            let age = distance / Self.threadLife(index)
            guard age < 1.35 else { return [] }

            let points = threadPoints(index, start: start, distance: distance)
            let isThick = Self.random(index, 7) > 0.88
            let width = (isThick ? 1.5 : 0.45 + 0.5 * Self.random(index, 8)) * max(1 - age * 0.65, 0.3)
            if age < 1 {
                return [Line(points: points, width: width, opacity: Double(0.62 - 0.3 * age))]
            }
            let left = 1 - (age - 1) / 0.35
            let count = max(Int(CGFloat(points.count) * 0.42 * left), 2)
            return [Array(points.prefix(count)), Array(points.suffix(count))].map {
                Line(points: $0, width: width, opacity: Double(0.3 * left))
            }
        }
    }

    /// Thin sheets of plastic that still hang between two threads.
    func films() -> [Line] {
        (0..<Self.threadCount - 1).compactMap { index in
            let distances = [index, index + 1].map { progress - Self.threadStart($0) }
            let life = min(Self.threadLife(index), Self.threadLife(index + 1)) * 0.8
            guard distances[1] > 0.01, distances[0] < life else { return nil }
            let first = threadPoints(index, start: Self.threadStart(index), distance: distances[0])
            let second = threadPoints(index + 1, start: Self.threadStart(index + 1), distance: distances[1])
            return Line(points: first + second.reversed(), width: 0,
                        opacity: Double(0.14 * (1 - distances[0] / life)))
        }
    }

    /// How many threads have snapped. Used for the small taps you feel.
    var snappedThreads: Int {
        (0..<Self.threadCount).filter { progress - Self.threadStart($0) > Self.threadLife($0) }.count
    }

    private static func threadStart(_ index: Int) -> CGFloat {
        (CGFloat(index) + random(index, 3)) / CGFloat(threadCount) * 0.98
    }

    private static func threadLife(_ index: Int) -> CGFloat {
        let chance = random(index, 4)
        return 0.07 + 0.34 * chance * chance * chance
    }

    private func threadPoints(_ index: Int, start: CGFloat, distance: CGFloat) -> [CGPoint] {
        // Both ends hold on to an edge, and the middle is dragged along.
        let slant = (Self.random(index, 5) - 0.45) * 1.5 * distance
        let topX = min(max(start - slant, 0), 1), bottomX = min(max(start + slant, 0), 1)
        let top = CGPoint(x: topX, y: edgeY(at: topX, isUpper: true))
        let bottom = CGPoint(x: bottomX, y: edgeY(at: bottomX, isUpper: false))
        let middle = CGPoint(x: start + distance * (0.1 + 0.75 * Self.random(index, 6)), y: 0.5)
        return (0...16).map { step in
            let t = CGFloat(step) / 16
            return Self.mix(Self.mix(top, middle, t), Self.mix(middle, bottom, t), t)
        }
    }

    // MARK: Creases

    /// Fine creases in the plastic that is still on, all pointing at the tip.
    func creases() -> [Line] {
        let tip = CGPoint(x: progress, y: 0.5)
        let strength = min(progress * 5, 1)
        return (0..<Self.creaseCount).compactMap { index in
            let point = CGPoint(x: Self.random(index, 31) * 1.1, y: Self.random(index, 32) * 1.1 - 0.05)
            let toTip = CGPoint(x: tip.x - point.x, y: tip.y - point.y)
            let distance = (toTip.x * toTip.x + toTip.y * toTip.y).squareRoot()
            guard distance < 0.6, distance > 0.03 else { return nil }
            let length = 0.2 + 0.45 * Self.random(index, 33)
            let end = CGPoint(x: point.x + toTip.x * length, y: point.y + toTip.y * length)
            let near = 1 - distance / 0.6
            return Line(points: [point, end], width: 0.4 + 1.3 * Self.random(index, 34),
                        opacity: Double(strength * near * (0.25 + 0.5 * Self.random(index, 35))))
        }
    }

    private static func mix(_ a: CGPoint, _ b: CGPoint, _ share: CGFloat) -> CGPoint {
        CGPoint(x: a.x + (b.x - a.x) * share, y: a.y + (b.y - a.y) * share)
    }

    // MARK: Fixed random numbers, from 0 to 1

    private static func random(_ index: Int, _ seed: Int) -> CGFloat {
        var bits = UInt64(truncatingIfNeeded: index &* 7919 &+ seed &* 104_729 &+ 1)
        bits = (bits ^ (bits >> 30)) &* 0xBF58_476D_1CE4_E5B9
        bits = (bits ^ (bits >> 27)) &* 0x94D0_49BB_1331_11EB
        bits ^= bits >> 31
        return CGFloat(bits % 10_000) / 10_000
    }

    /// A jagged line through random heights.
    private static func bumps(_ x: CGFloat, _ seed: Int) -> CGFloat {
        let index = Int(x.rounded(.down)), part = x - x.rounded(.down)
        // Rising slowly and dropping fast gives plastic its sharp points.
        let lean = part * part
        return random(index, seed) * (1 - lean) + random(index + 1, seed) * lean
    }
}
