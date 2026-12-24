import SwiftUI

/// The maths behind the record shelf: where each record stands, how it looks
/// from the middle of the screen, and which record a tap lands on.
///
/// Change the numbers at the top to adjust the look. Most are a share of the
/// screen's width, so the shelf looks the same on every iPhone.
struct ShelfGeometry: Equatable {
    /// The width of the screen area the shelf fills.
    let width: CGFloat

    // The resting shelf.

    /// Height of a record.
    static let heightShare: CGFloat = 0.72
    /// Height (and depth) of a record.
    var side: CGFloat { width * Self.heightShare }
    /// Distance between two records.
    var spacing: CGFloat { width * 0.175 }
    /// Thickness of a record.
    var thickness: CGFloat { width * 0.034 }
    /// How far away your eyes are. Smaller makes the depth stronger.
    var eyeDistance: CGFloat { width * 0.78 }
    /// How much bigger the middle record gets as it steps forward.
    let middleGrowth: CGFloat = 0.06

    // When a record is open.

    /// Size of the open cover.
    var openSide: CGFloat { width * 0.66 }
    /// Size of the closed records beside it, compared to the resting shelf.
    /// They end up about 60% as tall as the open cover.
    let closedScale: CGFloat = 0.545
    /// The empty space between the open cover and the records beside it.
    let openGap: CGFloat = Spacing.l

    enum Face {
        case spine
        case right // Seen on records left of the middle, and when open.
        case left  // Seen on records right of the middle.
    }

    /// How a record stands. SwiftUI animates between two of these.
    struct Pose: Equatable {
        /// Distance from the middle of the shelf.
        var x: CGFloat
        /// 0 on the shelf, 1 open and facing you.
        var openness: CGFloat = 0
        /// Size on screen. The perspective stays the same.
        var scale: CGFloat = 1
        /// How far it slides sideways on screen to make room.
        var slide: CGFloat = 0
        /// How far it is moved down on screen. Negative is up.
        var lift: CGFloat = 0
    }

    func pose(of index: Int, scroll: CGFloat, opened: Int?) -> Pose {
        guard let opened else {
            return Pose(x: (CGFloat(index) - scroll) * spacing)
        }
        guard index != opened else { return Pose(x: 0, openness: 1) }

        // The closed records keep their shelf look. Each side just shrinks
        // and slides outward until the gap beside the open cover is clear.
        let nearestEdge = (spacing - thickness / 2) / (1 + side / eyeDistance)
        let slide = openSide / 2 + openGap - closedScale * nearestEdge
        return Pose(x: CGFloat(index - opened) * spacing,
                    scale: closedScale,
                    slide: index < opened ? -slide : slide)
    }

    /// How a record hangs in the grid, exactly where `AlbumPager` shows its cover.
    /// Records on other pages wait beside the screen.
    func wallPose(of index: Int, page: Int, resting: Pose) -> Pose {
        let place = index - page * 4
        guard (0..<4).contains(place) else {
            var pose = resting
            pose.slide += place < 0 ? -width : width
            return pose
        }
        let cover = (width - 2 * Spacing.xl - Spacing.xxl) / 2
        let column = CGFloat(place % 2), row = CGFloat(place / 2)
        let middleX = Spacing.xl + cover / 2 + column * (cover + Spacing.xxl)
        let middleY = cover / 2 + row * (cover + Ledge.height + Spacing.xl)
        // The front of a record is half its thickness closer to you, so it looks a bit bigger.
        let closeness = 1 - thickness / 2 / eyeDistance
        return Pose(x: 0, openness: 1, scale: cover / openSide * closeness,
                    slide: middleX - width / 2, lift: middleY - side / 2)
    }

    /// Places a flat face in 3D, then flattens it the way your eye would see it.
    /// `size` is the size the face is drawn at before it is placed.
    func transform(face: Face, pose: Pose, size: CGSize) -> ProjectionTransform? {
        guard width > 0, size.width > 0, size.height > 0 else { return nil }
        let angle = pose.openness * .pi / 2
        let sine = sin(angle), cosine = cos(angle)

        // 1 in the middle, fading to 0 one record away, easing in and out.
        let nearness = max(0, 1 - abs(pose.x) / spacing)
        let step = nearness * nearness * (3 - 2 * nearness) * (1 - pose.openness)
        let scale = 1 - (1 - openSide / side) * pose.openness + middleGrowth * step
        let centerX = pose.x - pose.openness * openSide / 2
        let half = thickness / 2

        // Where the face's left edge starts (x, z), and where it runs to.
        let start: (x: CGFloat, z: CGFloat)
        let run: (x: CGFloat, z: CGFloat)
        switch face {
        case .spine:
            start = (-half * cosine, -half * sine)
            run = (2 * half * cosine, 2 * half * sine)
        case .right:
            start = (half * cosine, half * sine)
            run = (side * sine, -side * cosine)
        case .left:
            start = (-half * cosine + side * sine, -half * sine - side * cosine)
            run = (-side * sine, side * cosine)
        }

        // Things further back (smaller z) are divided by a bigger number, so they shrink.
        let originW = 1 - start.z / eyeDistance
        let runW = -run.z / eyeDistance / size.width
        // The size and slide on screen come last, so they don't change the perspective.
        let originX = pose.scale * (centerX + scale * start.x) + pose.slide * originW
        let runX = pose.scale * scale * run.x / size.width + pose.slide * runW

        // Skip faces that point away from you.
        guard runX * originW - originX * runW > 0.0001 else { return nil }

        let height = pose.scale * scale * side
        let middleX = width / 2
        let middleY = side / 2 + pose.lift
        var result = ProjectionTransform()
        result.m11 = runX + middleX * runW
        result.m12 = middleY * runW
        result.m13 = runW
        result.m21 = 0
        result.m22 = height / size.height
        result.m23 = 0
        result.m31 = originX + middleX * originW
        result.m32 = -height / 2 + middleY * originW
        result.m33 = originW
        return result
    }

    /// The left and right edge of a face on screen, or nil if it can't be seen.
    func screenEdges(face: Face, pose: Pose) -> ClosedRange<CGFloat>? {
        let size = CGSize(width: face == .spine ? thickness : side, height: side)
        guard let place = transform(face: face, pose: pose, size: size) else { return nil }
        let left = place.m31 / place.m33
        let right = (size.width * place.m11 + place.m31) / (size.width * place.m13 + place.m33)
        return min(left, right)...max(left, right)
    }

    /// The record under a tap, or nil for an empty spot.
    func record(at point: CGPoint, scroll: CGFloat, opened: Int?, count: Int) -> Int? {
        let x = point.x - width / 2
        let y = point.y - side / 2
        if let opened {
            if abs(x) <= openSide / 2, abs(y) <= openSide / 2 { return opened }
            // Above or below the small records is empty.
            if abs(y) > side * closedScale / 2 + Spacing.s { return nil }
        }

        // Records nearer the middle stand in front, so check those first.
        let nearest = (0..<count)
            .filter { $0 != opened }
            .map { (index: $0, pose: pose(of: $0, scroll: scroll, opened: opened)) }
            .sorted { abs($0.pose.x) < abs($1.pose.x) }

        for record in nearest {
            let isHit = [Face.spine, .left, .right].contains { face in
                screenEdges(face: face, pose: record.pose)?.contains(point.x) ?? false
            }
            if isHit { return record.index }
        }

        // Spines are thin, so allow a near miss.
        func distance(_ pose: Pose) -> CGFloat { abs(pose.scale * pose.x + pose.slide - x) }
        guard let closest = nearest.min(by: { distance($0.pose) < distance($1.pose) }),
              distance(closest.pose) <= 22 else { return nil }
        return closest.index
    }
}
