import SwiftUI

struct HairlineDivider: View {
    var inset: CGFloat = 0
    @EnvironmentObject var model: AppModel
    @Environment(\.colorScheme) var scheme
    @Environment(\.accessibilityReduceTransparency) var reduceTransparency
    @Environment(\.colorSchemeContrast) var contrast

    var body: some View {
        let effectiveScheme: ColorScheme = model.preferences.material == .glass ? scheme : .light
        let palette = Tokens.Palette.resolve(
            material: model.preferences.material,
            colorScheme: effectiveScheme,
            reduceTransparency: reduceTransparency,
            increasedContrast: contrast == .increased
        )
        Rectangle()
            .fill(palette.hairline)
            .frame(height: contrast == .increased ? 1.0 : 0.5)
            .padding(.horizontal, inset)
    }
}

struct SubtleButton: ButtonStyle {
    var primary = false
    var compact = false
    var height: CGFloat = Tokens.Control.sm
    var accentTint: Color? = nil

    func makeBody(configuration: Configuration) -> some View {
        SubtleButtonBody(
            configuration: configuration,
            primary: primary,
            compact: compact,
            height: height,
            accentTint: accentTint
        )
    }
}

private struct SubtleButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let primary: Bool
    let compact: Bool
    let height: CGFloat
    let accentTint: Color?

    @State private var hovered = false
    @EnvironmentObject var model: AppModel
    @Environment(\.isEnabled) var enabled
    @Environment(\.colorScheme) var scheme
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @Environment(\.colorSchemeContrast) var contrast

    private var effectiveScheme: ColorScheme { model.preferences.material == .glass ? scheme : .light }
    private var radius: CGFloat { height <= Tokens.Control.sm ? Tokens.Radius.xs : Tokens.Radius.sm }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let animate = !reduceMotion && !model.reduceMotion
        let fillTint = accentTint ?? Color.accentColor

        configuration.label
            .font(.system(size: 12, weight: primary ? .semibold : .medium))
            .foregroundStyle(primary ? Color.white : (effectiveScheme == .dark ? Color.white.opacity(0.90) : Color.black.opacity(0.82)))
            .padding(.horizontal, compact ? 0 : 11)
            .frame(minWidth: height, minHeight: height)
            .background {
                if primary {
                    shape.fill(fillTint.opacity(hovered ? 0.90 : 1.0))
                } else {
                    shape.fill(
                        effectiveScheme == .dark
                            ? Color.white.opacity(hovered ? 0.12 : 0.06)
                            : Color.black.opacity(hovered ? 0.08 : 0.04)
                    )
                }
            }
            .overlay(
                shape.strokeBorder(
                    primary
                        ? Color.white.opacity(contrast == .increased ? 0.45 : 0.12)
                        : (effectiveScheme == .dark ? Color.white : Color.black).opacity(contrast == .increased ? 0.40 : 0.07),
                    lineWidth: contrast == .increased ? 1.2 : 0.5
                )
            )
            .brightness(configuration.isPressed ? -0.05 : 0)
            .opacity(enabled ? 1 : 0.36)
            .scaleEffect(configuration.isPressed && animate ? 0.97 : 1)
            .contentShape(shape)
            .onHover { hovered = $0 }
            .animation(animate ? Tokens.Motion.hover : nil, value: hovered)
    }
}

struct GhostIconButton: View {
    let symbol: String
    let title: String
    var active = false
    var size: CGFloat = Tokens.Control.sm
    var action: () -> Void

    @State private var hovered = false
    @EnvironmentObject var model: AppModel
    @Environment(\.colorScheme) var scheme
    @Environment(\.isEnabled) var enabled

    private var effectiveScheme: ColorScheme { model.preferences.material == .glass ? scheme : .light }

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size <= 26 ? 12 : 13, weight: .medium))
                .foregroundStyle(
                    active
                        ? Color.accentColor
                        : (effectiveScheme == .dark
                            ? Color.white.opacity(hovered ? 0.95 : 0.65)
                            : Color.black.opacity(hovered ? 0.88 : 0.52))
                )
                .frame(width: size, height: size)
                .background(
                    RoundedRectangle(cornerRadius: Tokens.Radius.xs, style: .continuous)
                        .fill(
                            active
                                ? Color.accentColor.opacity(effectiveScheme == .dark ? 0.20 : 0.12)
                                : (hovered
                                    ? (effectiveScheme == .dark ? Color.white.opacity(0.09) : Color.black.opacity(0.06))
                                    : .clear)
                        )
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(enabled ? 1 : 0.32)
        .onHover { hovered = $0 }
        .help(title)
        .accessibilityLabel(title)
    }
}

struct StatusPill: View {
    let text: String
    var accent = false
    var tint: Color? = nil
    var showDot: Bool = true
    @EnvironmentObject var model: AppModel
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.colorSchemeContrast) var contrast

    var body: some View {
        let effectiveScheme: ColorScheme = model.preferences.material == .glass ? colorScheme : .light
        let baseTint = tint ?? Color.accentColor
        HStack(spacing: 5) {
            if showDot && (accent || tint != nil) {
                Circle().fill(baseTint).frame(width: 5.5, height: 5.5)
            }
            Text(text)
                .font(.system(size: 11, weight: .semibold))
                .monospacedDigit()
                .lineLimit(1)
        }
        .foregroundStyle(
            accent
                ? (effectiveScheme == .dark ? Color.white.opacity(0.94) : baseTint)
                : (contrast == .increased ? Color.primary : Color.secondary)
        )
        .padding(.horizontal, 8)
        .frame(height: 22)
        .background(
            (accent ? baseTint.opacity(effectiveScheme == .dark ? 0.26 : 0.13) : (effectiveScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.05))),
            in: Capsule(style: .continuous)
        )
        .overlay(
            Capsule(style: .continuous).strokeBorder(
                accent ? baseTint.opacity(contrast == .increased ? 0.65 : 0.25) : Color.primary.opacity(contrast == .increased ? 0.40 : 0.05),
                lineWidth: contrast == .increased ? 1.0 : 0.5
            )
        )
    }
}

struct CurrentWeekButton: View {
    @EnvironmentObject var model: AppModel
    var body: some View {
        Button { model.returnToCurrentWeek() } label: {
            Text(model.l("thisWeek")).fixedSize()
        }
        .buttonStyle(SubtleButton(height: Tokens.Control.sm))
        .accessibilityIdentifier("return-current-week")
        .help(model.l("thisWeek"))
    }
}
