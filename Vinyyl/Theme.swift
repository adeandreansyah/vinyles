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
    static let large: CGFloat = 24
}

/// The three text styles in the design.
/// `relativeTo` is what makes them grow with the iPhone's text size setting.
enum TextStyle {
    case header   // "Vinyyl"
    case title    // song title, shelf name
    case caption  // artist name, number of albums

    var font: Font {
        switch self {
        case .header: .custom("PlusJakartaSans-Bold", size: 16, relativeTo: .headline)
        case .title: .custom("PlusJakartaSans-Bold", size: 14, relativeTo: .subheadline)
        case .caption: .custom("PlusJakartaSans-Regular", size: 12, relativeTo: .caption)
        }
    }

    /// -2% letter spacing.
    var tracking: CGFloat {
        switch self {
        case .header: -0.32
        case .title: -0.28
        case .caption: -0.24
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
