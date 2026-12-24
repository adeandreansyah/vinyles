import SwiftUI

/// Where the drawer rests, and where it goes when you let go.
///
/// The whole screen is one long scroll view: the main screen first, the drawer
/// after it. Scrolling pulls the drawer up while the main screen stays in place.
/// All numbers here are scroll distances from the top.
struct DrawerGeometry: Equatable {
    var viewHeight: CGFloat = 0
    var topInset: CGFloat = 0
    var bottomInset: CGFloat = 0
    var homeHeight: CGFloat = 0

    /// How much of the drawer shows when it is closed.
    static let peek: CGFloat = 130
    /// Room for the floating bar at the bottom.
    static let barHeight: CGFloat = 68

    /// Leaves exactly the peek below the main screen, if it fits.
    var minimumHomeHeight: CGFloat {
        max(0, viewHeight - bottomInset - Self.peek)
    }

    /// The drawer is closed here. This is 0, except when the main screen is too
    /// tall for the iPhone. Then you first scroll the rest of it into view.
    var closed: CGFloat {
        max(0, homeHeight + bottomInset + Self.barHeight - viewHeight)
    }

    /// The drawer is fully open here, just below the status bar.
    var open: CGFloat {
        max(closed + 1, homeHeight - topInset - Spacing.s)
    }

    /// Tall enough to cover the main screen when open.
    var drawerHeight: CGFloat {
        max(0, viewHeight - topInset - Spacing.s)
    }

    /// Where a swipe should end. The drawer never stops halfway.
    func settle(target: CGFloat, start: CGFloat) -> CGFloat {
        if start > open + 1 {
            // Scrolling back up through a long drawer stops at its top.
            return max(target, open)
        }
        guard target > closed, target < open else { return target }
        let threshold: CGFloat = 60
        if start >= open - 1 { return target < open - threshold ? closed : open }
        if start <= closed + 1 { return target > closed + threshold ? open : closed }
        return target < start ? closed : open
    }
}
