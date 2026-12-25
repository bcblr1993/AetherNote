import SwiftUI

/// Converged design tokens anchored in authentic stationery paper, Apple Gallery light, and macOS 26/27 OLED Liquid Glass.
enum Tokens {
    enum Radius {
        static let xs: CGFloat = 8
        static let sm: CGFloat = 10
        static let md: CGFloat = 12
        static let lg: CGFloat = 14
        static let xl: CGFloat = 18
        static let floating: CGFloat = 22
        static let window: CGFloat = 24
    }

    enum Control {
        static let xs: CGFloat = 20
        static let sm: CGFloat = 28
        static let md: CGFloat = 34
    }

    enum Motion {
        static let hover: Animation = .easeOut(duration: 0.14)
        static let transition: Animation = .timingCurve(0.22, 1, 0.36, 1, duration: 0.24)
        static let spring: Animation = .spring(response: 0.50, dampingFraction: 0.72)
        static let quickSpring: Animation = .spring(response: 0.28, dampingFraction: 0.80)
    }

    struct Palette {
        let canvas: Color
        let chrome: Color
        let surface: Color
        let elevated: Color
        let primaryInk: Color
        let secondaryInk: Color
        let tertiaryInk: Color
        let hairline: Color
        let strongBorder: Color
        let dayWashOpacity: Double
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
                    canvas: Color(red: 0.988, green: 0.976, blue: 0.945),
                    chrome: Color(red: 0.961, green: 0.941, blue: 0.898),
                    surface: Color(red: 0.949, green: 0.925, blue: 0.878),
                    elevated: Color(red: 1.000, green: 0.996, blue: 0.984),
                    primaryInk: Color(red: 0.118, green: 0.102, blue: 0.086),
                    secondaryInk: Color(red: 0.420, green: 0.380, blue: 0.333),
                    tertiaryInk: Color(red: 0.580, green: 0.537, blue: 0.482),
                    hairline: Color(red: 0.24, green: 0.19, blue: 0.13).opacity(increasedContrast ? 0.36 : 0.10),
                    strongBorder: Color(red: 0.24, green: 0.19, blue: 0.13).opacity(increasedContrast ? 0.56 : 0.18),
                    dayWashOpacity: 0.12,
                    usesGlassChrome: false
                )
            case .white:
                return Palette(
                    canvas: Color.white,
                    chrome: Color(red: 0.972, green: 0.972, blue: 0.978),
                    surface: Color(red: 0.953, green: 0.953, blue: 0.963),
                    elevated: Color.white,
                    primaryInk: Color(red: 0.067, green: 0.067, blue: 0.075),
                    secondaryInk: Color(red: 0.400, green: 0.400, blue: 0.420),
                    tertiaryInk: Color(red: 0.565, green: 0.565, blue: 0.588),
                    hairline: Color.black.opacity(increasedContrast ? 0.34 : 0.075),
                    strongBorder: Color.black.opacity(increasedContrast ? 0.54 : 0.16),
                    dayWashOpacity: 0.09,
                    usesGlassChrome: false
                )
            case .glass:
                if colorScheme == .dark {
                    return Palette(
                        canvas: Color(red: 0.047, green: 0.047, blue: 0.055).opacity(reduceTransparency ? 1.0 : 0.88),
                        chrome: Color(red: 0.065, green: 0.065, blue: 0.075).opacity(reduceTransparency ? 1.0 : 0.72),
                        surface: Color.white.opacity(reduceTransparency ? 0.09 : 0.06),
                        elevated: Color(red: 0.095, green: 0.095, blue: 0.110).opacity(reduceTransparency ? 1.0 : 0.94),
                        primaryInk: Color.white.opacity(0.96),
                        secondaryInk: Color.white.opacity(0.60),
                        tertiaryInk: Color.white.opacity(0.42),
                        hairline: Color.white.opacity(increasedContrast ? 0.34 : 0.085),
                        strongBorder: Color.white.opacity(increasedContrast ? 0.52 : 0.18),
                        dayWashOpacity: 0.15,
                        usesGlassChrome: !reduceTransparency
                    )
                } else {
                    return Palette(
                        canvas: Color.white.opacity(reduceTransparency ? 1.0 : 0.90),
                        chrome: Color(white: 0.97, opacity: reduceTransparency ? 1.0 : 0.74),
                        surface: Color.black.opacity(reduceTransparency ? 0.06 : 0.04),
                        elevated: Color.white.opacity(reduceTransparency ? 1.0 : 0.96),
                        primaryInk: Color(red: 0.07, green: 0.07, blue: 0.08),
                        secondaryInk: Color.black.opacity(0.56),
                        tertiaryInk: Color.black.opacity(0.38),
                        hairline: Color.black.opacity(increasedContrast ? 0.32 : 0.075),
                        strongBorder: Color.black.opacity(increasedContrast ? 0.50 : 0.15),
                        dayWashOpacity: 0.10,
                        usesGlassChrome: !reduceTransparency
                    )
                }
            }
        }
    }
}
