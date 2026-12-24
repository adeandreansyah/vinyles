import SwiftUI

/// The maths behind the record shelf: where each record stands, how it looks
/// from the middle of the screen, and which record a tap lands on.
///
/// Change the numbers at the top to adjust the look.
struct ShelfGeometry: Equatable {
    /// The width of the screen area the shelf fills.
    let width: CGFloat

    /// Height of a record, as a share of the width.
    static let heightShare: CGFloat = 0.72

    /// Height (and depth) of a record.
    var side: CGFloat { width * Self.heightShare }
    /// Distance between two records.
    var spacing: CGFloat { width * 0.175 }
    /// Thickness of a record.
    var thickness: CGFloat { width * 0.034 }
    /// How far away your eyes are. Smaller makes the depth stronger.
    var eyeDistance: CGFloat { width * 0.78 }
    /// Size of a pulled-out record compared to one on the shelf.
    let openScale: CGFloat = 0.78
    /// The empty space on each side of a pulled-out record.
    let openGap: CGFloat = Spacing.s
    /// How much bigger the middle record gets as it steps forward.
    let middleGrowth: CGFloat = 0.06

    enum Face {
        case spine
        case right // Seen on records left of the middle, and when pulled out.
        case left  // Seen on records right of the middle.
    }

    /// Where a record stands, measured from the middle of the shelf.
    func position(of index: Int, scroll: CGFloat, opened: Int?) -> CGFloat {
        guard let opened else { return (CGFloat(index) - scroll) * spacing }
        // The pulled-out record moves to the middle and the others make room.
        let distance = CGFloat(index - opened) * spacing
        return distance + CGFloat((index - opened).signum()) * spacing
    }

    /// How far a record turns away from the middle. Zero on a resting shelf.
    /// When a record is pulled out, the others turn outward just enough to
    /// leave `openGap` empty beside it.
    func turn(of index: Int, opened: Int?) -> CGFloat {
        guard let opened, index != opened else { return 0 }
        let half = thickness / 2
        // Where the open cover ends on screen, plus the gap.
        let target = side * openScale / 2 / (1 - half / eyeDistance) + openGap
        // The front edge of the record next to it.
        let front = 2 * spacing - half
        // Solves for the angle that puts that record's back edge on the target.
        let depth = target * side / eyeDistance
        let angle = atan2(depth, side) + asin((target - front) / hypot(side, depth))
        return CGFloat((index - opened).signum()) * angle
    }

    /// Places a flat face in 3D, then flattens it the way your eye would see it.
    /// `openness` goes from 0 (on the shelf) to 1 (pulled out, facing you).
    /// `turn` is the angle from `turn(of:opened:)`.
    func transform(face: Face, x: CGFloat, openness: CGFloat, turn: CGFloat) -> ProjectionTransform? {
        let angle = openness * .pi / 2 + turn
        let sine = sin(angle), cosine = cos(angle)
        let half = thickness / 2
        // 1 in the middle, fading to 0 one record away. Squaring makes it ease in and out.
        let nearness = max(0, 1 - abs(x) / spacing)
        let step = nearness * nearness * (3 - 2 * nearness) * (1 - openness)
        let scale = 1 - (1 - openScale) * openness + middleGrowth * step
        let centerX = x - openness * side * openScale / 2

        // Where the face's left edge starts (x, z) and which way it runs.
        let start: (x: CGFloat, z: CGFloat)
        let run: (x: CGFloat, z: CGFloat)
        switch face {
        case .spine:
            start = (-half * cosine, -half * sine)
            run = (cosine, sine)
        case .right:
            start = (half * cosine, half * sine)
            run = (sine, -cosine)
        case .left:
            start = (-half * cosine + side * sine, -half * sine - side * cosine)
            run = (-sine, cosine)
        }

        let originX = centerX + scale * start.x
        let runX = scale * run.x
        // Things further back (smaller z) are divided by a bigger number, so they shrink.
        let originW = 1 - start.z / eyeDistance
        let runW = -run.z / eyeDistance

        // Skip faces that point away from you.
        guard runX * originW - originX * runW > 0.0001 else { return nil }

        let middleX = width / 2
        let middleY = side / 2
        var result = ProjectionTransform()
        result.m11 = runX + middleX * runW
        result.m12 = middleY * runW
        result.m13 = runW
        result.m21 = 0
        result.m22 = scale
        result.m23 = 0
        result.m31 = originX + middleX * originW
        result.m32 = -scale * side / 2 + middleY * originW
        result.m33 = originW
        return result
    }

    /// The left and right edge of a face on screen, or nil if it can't be seen.
    func screenEdges(face: Face, x: CGFloat, openness: CGFloat,
                     turn: CGFloat) -> ClosedRange<CGFloat>? {
        guard let place = transform(face: face, x: x, openness: openness, turn: turn) else {
            return nil
        }
        let faceWidth = face == .spine ? thickness : side
        let left = place.m31 / place.m33
        let right = (faceWidth * place.m11 + place.m31) / (faceWidth * place.m13 + place.m33)
        return min(left, right)...max(left, right)
    }

    /// The record under a tap, or nil for an empty gap.
    func record(at point: CGPoint, scroll: CGFloat, opened: Int?, count: Int) -> Int? {
        let x = point.x - width / 2
        if let opened, abs(x) <= side * openScale / 2 {
            return opened
        }

        // Records nearer the middle stand in front, so check those first.
        let nearest = (0..<count)
            .filter { $0 != opened }
            .map { (index: $0, x: position(of: $0, scroll: scroll, opened: opened)) }
            .sorted { abs($0.x) < abs($1.x) }

        for record in nearest {
            let turn = turn(of: record.index, opened: opened)
            let isHit = [Face.spine, .left, .right].contains { face in
                guard let edges = screenEdges(face: face, x: record.x, openness: 0, turn: turn) else {
                    return false
                }
                return edges.contains(point.x)
            }
            if isHit { return record.index }
        }

        // Spines in the middle are thin, so allow a near miss.
        guard opened == nil, let closest = nearest.min(by: { abs($0.x - x) < abs($1.x - x) }),
              abs(closest.x - x) <= 22 else { return nil }
        return closest.index
    }
}
