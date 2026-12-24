import SwiftUI

/// How a record travels between the wall and the shelf.
///
/// From the wall it comes towards you, turns its spine to you, lines up above
/// its place, and drops in. The way back is the same, in reverse.
struct RecordTrip: Equatable {
    /// Seconds between two records setting off.
    static let stagger = 0.07
    /// Seconds until the first record lands.
    static let landing = 0.5
    /// Seconds for the last little bounce.
    static let settling = 0.35

    /// How the record hangs on the wall.
    let wall: ShelfGeometry.Pose
    /// Its turn: 0 goes first. Records that aren't on this page of the wall have
    /// none. They just slide in from the side.
    let turn: Int?
    let isOnWall: Bool

    var animation: Animation {
        guard let turn else { return .spring(duration: 0.5, bounce: 0) }
        return .spring(duration: 0.75, bounce: 0.18).delay(Double(turn) * Self.stagger)
    }

    /// This part of the trip is the drop into the shelf. The rest is the flight.
    private static let drop: CGFloat = 0.35
    /// How high above its place a record lines up, compared to its height.
    private static let hover: CGFloat = 0.18
    /// How much bigger a record gets halfway, as it comes towards you.
    private static let approach: CGFloat = 0.12

    /// Where the record is when it is this far: 0 is on the shelf, 1 on the wall.
    /// The bounce at the end goes a little past both.
    func pose(at progress: CGFloat, shelf: ShelfGeometry.Pose, side: CGFloat) -> ShelfGeometry.Pose {
        guard turn != nil else { return Self.mix(shelf, wall, progress) }

        var above = shelf
        above.lift -= Self.hover * side * shelf.scale
        guard progress > Self.drop else {
            return Self.mix(shelf, above, progress / Self.drop)
        }
        let flight = (progress - Self.drop) / (1 - Self.drop)
        let part = min(flight, 1)
        var pose = Self.mix(above, wall, part * part * (3 - 2 * part))
        // Past the end this turns negative, which presses the record onto the wall.
        pose.scale *= 1 + Self.approach * sin(flight * .pi)
        return pose
    }

    private static func mix(_ a: ShelfGeometry.Pose, _ b: ShelfGeometry.Pose,
                            _ share: CGFloat) -> ShelfGeometry.Pose {
        func between(_ from: CGFloat, _ to: CGFloat) -> CGFloat { from + (to - from) * share }
        return ShelfGeometry.Pose(x: between(a.x, b.x),
                                  openness: min(max(between(a.openness, b.openness), 0), 1),
                                  scale: between(a.scale, b.scale),
                                  slide: between(a.slide, b.slide),
                                  lift: between(a.lift, b.lift))
    }
}
