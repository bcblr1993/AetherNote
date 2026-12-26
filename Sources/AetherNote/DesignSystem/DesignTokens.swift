import SwiftUI

/// Converged Apple-native minimal tokens (Apple Journal × Things 3 × Linear).
/// Strict 4-tier color system: Canvas, Surface, Ink, Single Accent.
enum Tokens {
    enum Radius {
        static let xs: CGFloat = 6
        static let sm: CGFloat = 8
        static let md: CGFloat = 11
        static let lg: CGFloat = 14
        static let xl: CGFloat = 18
        static let window: CGFloat = 20
    }

    enum Control {
        static let xs: CGFloat = 22
        static let sm: CGFloat = 28
        static let md: CGFloat = 34
    }

    enum Motion {
        static let hover: Animation = .easeOut(duration: 0.13)
        static let smooth: Animation = .timingCurve(0.22, 1, 0.36, 1, duration: 0.22)
        static let spring: Animation = .spring(response: 0.34, dampingFraction: 0.80)
    }

    struct Palette {
        let canvas: Color
        let sidebar: Color
        let surface: Color
        let elevated: Color
        let primaryInk: Color
        let secondaryInk: Color
        let tertiaryInk: Color
        let hairline: Color
        let strongBorder: Color
        let accent: Color
        let usesGlass: Bool

        static func resolve(
            material: MaterialStyle,
            colorScheme: ColorScheme,
            reduceTransparency: Bool,
            increasedContrast: Bool
        ) -> Palette {
            switch material {
            case .paper:
                return Palette(
                    canvas: Color(red: 0.990, green: 0.980, blue: 0.955),
                    sidebar: Color(red: 0.962, green: 0.946, blue: 0.912),
                    surface: Color(red: 0.948, green: 0.928, blue: 0.888),
                    elevated: Color(red: 1.000, green: 0.996, blue: 0.986),
                    primaryInk: Color(red: 0.11, green: 0.10, blue: 0.09),
                    secondaryInk: Color(red: 0.41, green: 0.38, blue: 0.34),
                    tertiaryInk: Color(red: 0.56, green: 0.52, blue: 0.47),
                    hairline: Color(red: 0.24, green: 0.19, blue: 0.13).opacity(increasedContrast ? 0.36 : 0.09),
                    strongBorder: Color(red: 0.24, green: 0.19, blue: 0.13).opacity(increasedContrast ? 0.56 : 0.16),
                    accent: Color(red: 0.14, green: 0.44, blue: 0.92),
                    usesGlass: false
                )
            case .white:
                return Palette(
                    canvas: Color.white,
                    sidebar: Color(red: 0.965, green: 0.965, blue: 0.972),
                    surface: Color(red: 0.948, green: 0.948, blue: 0.958),
                    elevated: Color.white,
                    primaryInk: Color(red: 0.07, green: 0.07, blue: 0.08),
                    secondaryInk: Color(red: 0.40, green: 0.40, blue: 0.43),
                    tertiaryInk: Color(red: 0.57, green: 0.57, blue: 0.60),
                    hairline: Color.black.opacity(increasedContrast ? 0.34 : 0.075),
                    strongBorder: Color.black.opacity(increasedContrast ? 0.54 : 0.14),
                    accent: Color(red: 0.00, green: 0.48, blue: 1.00),
                    usesGlass: false
                )
            case .glass:
                if colorScheme == .dark {
                    return Palette(
                        canvas: Color(red: 0.062, green: 0.064, blue: 0.074),
                        sidebar: Color(red: 0.045, green: 0.047, blue: 0.056).opacity(reduceTransparency ? 1.0 : 0.84),
                        surface: Color.white.opacity(reduceTransparency ? 0.09 : 0.055),
                        elevated: Color(red: 0.100, green: 0.104, blue: 0.118),
                        primaryInk: Color.white.opacity(0.95),
                        secondaryInk: Color.white.opacity(0.60),
                        tertiaryInk: Color.white.opacity(0.42),
                        hairline: Color.white.opacity(increasedContrast ? 0.34 : 0.085),
                        strongBorder: Color.white.opacity(increasedContrast ? 0.52 : 0.16),
                        accent: Color(red: 0.36, green: 0.58, blue: 0.98),
                        usesGlass: !reduceTransparency
                    )
                } else {
                    return Palette(
                        canvas: Color.white,
                        sidebar: Color(red: 0.962, green: 0.964, blue: 0.974).opacity(reduceTransparency ? 1.0 : 0.82),
                        surface: Color.black.opacity(reduceTransparency ? 0.06 : 0.038),
                        elevated: Color.white,
                        primaryInk: Color(red: 0.07, green: 0.07, blue: 0.08),
                        secondaryInk: Color.black.opacity(0.56),
                        tertiaryInk: Color.black.opacity(0.38),
                        hairline: Color.black.opacity(increasedContrast ? 0.32 : 0.075),
                        strongBorder: Color.black.opacity(increasedContrast ? 0.50 : 0.14),
                        accent: Color(red: 0.00, green: 0.48, blue: 1.00),
                        usesGlass: !reduceTransparency
                    )
                }
            }
        }
    }
}
