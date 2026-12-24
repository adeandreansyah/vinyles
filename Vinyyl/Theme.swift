import SwiftUI

// The rules from the design: spacing, corner radius, type and color.
// Change a value here and it changes everywhere.

enum Spacing {
    static let xs: CGFloat = 4
    static let s: CGFloat = 8
    static let m: CGFloat = 12
    static let l: CGFloat = 16
    static let xl: CGFloat = 24
    static let xxl: CGFloat = 28
}

enum Radius {
    static let small: CGFloat = 4
    static let medium: CGFloat = 16
    static let large: CGFloat = 24
}

/// The text styles in the design.
/// `relativeTo` is what makes them grow with the iPhone's text size setting.
enum TextStyle {
    case header   // "Vinyyl"
    case title    // song title, shelf name
    case caption  // artist name, number of albums

    // The album page.
    case albumTitle
    case body        // artist, description, song titles
    case bodyStrong  // song numbers, "Peel to open the album"
    case badge       // genre, year, ratings
    case button      // Play, Rate

    var font: Font {
        switch self {
        case .header: .custom("PlusJakartaSans-Bold", size: 16, relativeTo: .headline)
        case .title: .custom("PlusJakartaSans-Bold", size: 14, relativeTo: .subheadline)
        case .caption: .custom("PlusJakartaSans-Regular", size: 12, relativeTo: .caption)
        case .albumTitle: .custom("PlusJakartaSans-SemiBold", size: 20, relativeTo: .title3)
        case .body: .custom("PlusJakartaSans-Regular", size: 14, relativeTo: .subheadline)
        case .bodyStrong: .custom("PlusJakartaSans-SemiBold", size: 14, relativeTo: .subheadline)
        case .badge: .custom("PlusJakartaSans-SemiBold", size: 11, relativeTo: .caption)
        case .button: .custom("PlusJakartaSans-Medium", size: 16, relativeTo: .headline)
        }
    }

    /// Letter spacing.
    var tracking: CGFloat {
        switch self {
        case .header: -0.32
        case .title: -0.28
        case .caption: -0.24
        case .albumTitle: -0.45
        case .body, .bodyStrong: -0.23
        case .badge: 0
        case .button: -0.2
        }
    }
}

extension Text {
    func style(_ style: TextStyle) -> Text {
        font(style.font).tracking(style.tracking)
    }
}

extension Color {
    /// The dark strip records stand on. Lighter in Dark Mode so it stays visible.
    static let ledge = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(white: 0.36, alpha: 1)
            : UIColor(white: 0.13, alpha: 1)
    })
}

enum SystemLook {
    /// iOS 26 and later draw the buttons at the top of a page as glass circles.
    /// Older versions only draw the icon, so there the app adds the circle.
    static let hasRoundTopButtons: Bool = {
        #if compiler(>=6.2)
        if #available(iOS 26, *) { return true }
        #endif
        return false
    }()
}

extension View {
    /// Liquid Glass on iOS 26 and later, a blurred material on iOS 18.
    @ViewBuilder
    func glassBackground(in shape: some InsettableShape) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26, *) {
            glassEffect(.regular.interactive(), in: shape)
        } else {
            background(.regularMaterial, in: shape)
        }
        #else
        background(.regularMaterial, in: shape)
        #endif
    }
}
