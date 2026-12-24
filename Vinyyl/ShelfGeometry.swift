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
    var openSide: CGFloat { width * 0.548 }
    /// Height of the closed records beside it.
    var tuckedHeight: CGFloat { openSide * 0.715 }
    /// Thickness of the closed records beside it.
    var tuckedThickness: CGFloat { width * 0.043 }
    /// The empty space between all of them.
    var openGap: CGFloat { width * 0.07 }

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
        /// 0 on the resting shelf, 1 when tucked away beside an open record.
        var tuck: CGFloat = 0
    }

    func pose(of index: Int, scroll: CGFloat, opened: Int?) -> Pose {
        guard let opened else {
            return Pose(x: (CGFloat(index) - scroll) * spacing)
        }
        guard index != opened else { return Pose(x: 0, openness: 1) }

        // Closed records line up evenly on both sides of the open one.
        let steps = CGFloat(abs(index - opened) - 1)
        let first = openSide / 2 + openGap + tuckedThickness / 2
        let distance = first + steps * (tuckedThickness + openGap)
        return Pose(x: index < opened ? -distance : distance, tuck: 1)
    }

    func spineSize(tuck: CGFloat) -> CGSize {
        CGSize(width: thickness + (tuckedThickness - thickness) * tuck,
               height: side + (tuckedHeight - side) * tuck)
    }

    /// Places a flat face in 3D, then flattens it the way your eye would see it.
    /// `size` is the size the face is drawn at before it is placed.
    func transform(face: Face, pose: Pose, size: CGSize) -> ProjectionTransform? {
        guard width > 0, size.width > 0, size.height > 0 else { return nil }
        let angle = pose.openness * .pi / 2
        let sine = sin(angle), cosine = cos(angle)

        // 1 in the middle, fading to 0 one record away, easing in and out.
        let nearness = max(0, 1 - abs(pose.x) / spacing)
        let step = nearness * nearness * (3 - 2 * nearness) * (1 - pose.openness) * (1 - pose.tuck)
        let scale = 1 - (1 - openSide / side) * pose.openness + middleGrowth * step
        let centerX = pose.x - pose.openness * openSide / 2

        // Tucked records fold their covers away, so only the spine is left.
        let depth = side * (1 - pose.tuck)
        let spine = spineSize(tuck: pose.tuck)
        let half = spine.width / 2

        // Where the face's left edge starts (x, z), and where it runs to.
        let start: (x: CGFloat, z: CGFloat)
        let run: (x: CGFloat, z: CGFloat)
        switch face {
        case .spine:
            start = (-half * cosine, -half * sine)
            run = (2 * half * cosine, 2 * half * sine)
        case .right:
            start = (half * cosine, half * sine)
            run = (depth * sine, -depth * cosine)
        case .left:
            start = (-half * cosine + depth * sine, -half * sine - depth * cosine)
            run = (-depth * sine, depth * cosine)
        }

        let originX = centerX + scale * start.x
        let runX = scale * run.x / size.width
        // Things further back (smaller z) are divided by a bigger number, so they shrink.
        let originW = 1 - start.z / eyeDistance
        let runW = -run.z / eyeDistance / size.width

        // Skip faces that point away from you.
        guard runX * originW - originX * runW > 0.0001 else { return nil }

        let height = scale * spine.height
        let middleX = width / 2
        let middleY = side / 2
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
        let size = face == .spine ? spineSize(tuck: pose.tuck) : CGSize(width: side, height: side)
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
            // Above or below the small spines is empty.
            if abs(y) > tuckedHeight / 2 + Spacing.s { return nil }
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
        guard let closest = nearest.min(by: { abs($0.pose.x - x) < abs($1.pose.x - x) }),
              abs(closest.pose.x - x) <= 22 else { return nil }
        return closest.index
    }
}
