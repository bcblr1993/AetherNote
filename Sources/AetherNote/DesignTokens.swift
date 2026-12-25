import SwiftUI

/// Converged design tokens aligned with Apple macOS 26/27 Liquid Glass and gallery paper systems.
enum Tokens {
    enum Radius {
        static let xs: CGFloat = 8
        static let sm: CGFloat = 10
        static let md: CGFloat = 12
        static let lg: CGFloat = 14
        static let xl: CGFloat = 16
        static let floating: CGFloat = 22
        static let window: CGFloat = 24
    }

    enum Control {
        static let xs: CGFloat = 20
        static let sm: CGFloat = 28
        static let md: CGFloat = 34
        static let lg: CGFloat = 40
    }

    enum Motion {
        static let hover: Animation = .easeOut(duration: 0.14)
        static let press: Animation = .easeOut(duration: 0.09)
        static let transition: Animation = .timingCurve(0.22, 1, 0.36, 1, duration: 0.24)
        static let spring: Animation = .spring(response: 0.52, dampingFraction: 0.68)
        static let quickSpring: Animation = .spring(response: 0.30, dampingFraction: 0.78)
    }

    struct Palette {
        let canvas: Color
        let sidebar: Color
        let surface: Color
        let elevated: Color
        let inputBackground: Color
        let primaryInk: Color
        let secondaryInk: Color
        let tertiaryInk: Color
        let hairline: Color
        let strongBorder: Color
        let cardTintOpacity: Double
        let usesGlassChrome: Bool

        static func resolve(
            material: MaterialStyle,
            colorScheme: ColorScheme,
            reduceTransparency: Bool,
            increasedContrast: Bool
        ) -> Palette {
            switch material {
            case .paper:
                return Palette(
                    canvas: Color(red: 0.980, green: 0.965, blue: 0.929),
                    sidebar: Color(red: 0.949, green: 0.925, blue: 0.875),
                    surface: Color(red: 0.996, green: 0.988, blue: 0.969),
                    elevated: Color(red: 1.000, green: 0.994, blue: 0.980),
                    inputBackground: Color(red: 0.965, green: 0.945, blue: 0.902),
                    primaryInk: Color(red: 0.125, green: 0.110, blue: 0.090),
                    secondaryInk: Color(red: 0.410, green: 0.373, blue: 0.325),
                    tertiaryInk: Color(red: 0.545, green: 0.502, blue: 0.447),
                    hairline: Color(red: 0.235, green: 0.188, blue: 0.125).opacity(increasedContrast ? 0.36 : 0.11),
                    strongBorder: Color(red: 0.235, green: 0.188, blue: 0.125).opacity(increasedContrast ? 0.55 : 0.18),
                    cardTintOpacity: 0.18,
                    usesGlassChrome: false
                )
            case .white:
                return Palette(
                    canvas: Color.white,
                    sidebar: Color(red: 0.961, green: 0.961, blue: 0.969),
                    surface: Color(red: 0.976, green: 0.976, blue: 0.984),
                    elevated: Color.white,
                    inputBackground: Color(red: 0.953, green: 0.953, blue: 0.965),
                    primaryInk: Color(red: 0.067, green: 0.067, blue: 0.075),
                    secondaryInk: Color(red: 0.388, green: 0.388, blue: 0.400),
                    tertiaryInk: Color(red: 0.557, green: 0.557, blue: 0.576),
                    hairline: Color.black.opacity(increasedContrast ? 0.32 : 0.08),
                    strongBorder: Color.black.opacity(increasedContrast ? 0.52 : 0.15),
                    cardTintOpacity: 0.14,
                    usesGlassChrome: false
                )
            case .glass:
                if colorScheme == .dark {
                    return Palette(
                        canvas: Color(white: 0.085, opacity: reduceTransparency ? 1.0 : 0.88),
                        sidebar: Color(white: 0.060, opacity: reduceTransparency ? 1.0 : 0.62),
                        surface: Color.white.opacity(reduceTransparency ? 0.08 : 0.055),
                        elevated: Color(white: 0.125, opacity: reduceTransparency ? 1.0 : 0.92),
                        inputBackground: Color.black.opacity(reduceTransparency ? 0.46 : 0.30),
                        primaryInk: Color.white.opacity(0.96),
                        secondaryInk: Color.white.opacity(0.62),
                        tertiaryInk: Color.white.opacity(0.45),
                        hairline: Color.white.opacity(increasedContrast ? 0.32 : 0.085),
                        strongBorder: Color.white.opacity(increasedContrast ? 0.50 : 0.16),
                        cardTintOpacity: 0.22,
                        usesGlassChrome: !reduceTransparency
                    )
                } else {
                    return Palette(
                        canvas: Color.white.opacity(reduceTransparency ? 1.0 : 0.88),
                        sidebar: Color(white: 0.96, opacity: reduceTransparency ? 1.0 : 0.60),
                        surface: Color.black.opacity(reduceTransparency ? 0.05 : 0.032),
                        elevated: Color.white.opacity(reduceTransparency ? 1.0 : 0.94),
                        inputBackground: Color.black.opacity(reduceTransparency ? 0.06 : 0.04),
                        primaryInk: Color.black.opacity(0.92),
                        secondaryInk: Color.black.opacity(0.58),
                        tertiaryInk: Color.black.opacity(0.42),
                        hairline: Color.black.opacity(increasedContrast ? 0.32 : 0.08),
                        strongBorder: Color.black.opacity(increasedContrast ? 0.50 : 0.15),
                        cardTintOpacity: 0.16,
                        usesGlassChrome: !reduceTransparency
                    )
                }
            }
        }
    }
}
