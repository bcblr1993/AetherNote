import SwiftUI
import AetherNoteCore

extension DayMood {
    var color: Color {
        Color(red: Double((rgb >> 16) & 255) / 255, green: Double((rgb >> 8) & 255) / 255, blue: Double(rgb & 255) / 255)
    }
    var titleKey: String {
        switch self {
        case .great: return "moodGreat"
        case .happy: return "moodHappy"
        case .calm: return "moodCalm"
        case .reflective: return "moodReflective"
        case .tired: return "moodTired"
        }
    }
}

struct HairlineDivider: View {
    var inset: CGFloat = 0
    @EnvironmentObject var model: AppModel
    @Environment(\.colorScheme) var scheme
    @Environment(\.accessibilityReduceTransparency) var reduceTransparency
    @Environment(\.colorSchemeContrast) var contrast

    var body: some View {
        let palette = model.palette(system: scheme, reduceTransparency: reduceTransparency, increasedContrast: contrast == .increased)
        Rectangle()
            .fill(palette.hairline)
            .frame(height: contrast == .increased ? 1.0 : 0.5)
            .padding(.horizontal, inset)
    }
}

struct ActionPillButton: ButtonStyle {
    var primary = false
    var height: CGFloat = Tokens.Control.sm
    var tint: Color? = nil

    func makeBody(configuration: Configuration) -> some View {
        ActionPillBody(configuration: configuration, primary: primary, height: height, tint: tint)
    }
}

private struct ActionPillBody: View {
    let configuration: ButtonStyleConfiguration
    let primary: Bool
    let height: CGFloat
    let tint: Color?

    @State private var hovered = false
    @EnvironmentObject var model: AppModel
    @Environment(\.isEnabled) var enabled
    @Environment(\.colorScheme) var scheme
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @Environment(\.accessibilityReduceTransparency) var reduceTransparency
    @Environment(\.colorSchemeContrast) var contrast

    var body: some View {
        let effective = model.effectiveColorScheme(system: scheme)
        let palette = model.palette(system: scheme, reduceTransparency: reduceTransparency, increasedContrast: contrast == .increased)
        let radius: CGFloat = height <= 28 ? Tokens.Radius.sm : Tokens.Radius.md
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let animate = !reduceMotion && !model.reduceMotion
        let fill = tint ?? palette.accent

        configuration.label
            .font(.system(size: 12, weight: primary ? .semibold : .medium))
            .foregroundStyle(primary ? Color.white : palette.primaryInk)
            .padding(.horizontal, 11)
            .frame(minHeight: height)
            .background {
                if primary {
                    shape.fill(fill.opacity(hovered ? 0.90 : 1.0))
                } else {
                    shape.fill(effective == .dark ? Color.white.opacity(hovered ? 0.12 : 0.065) : Color.black.opacity(hovered ? 0.075 : 0.04))
                }
            }
            .overlay(
                shape.strokeBorder(
                    primary ? Color.white.opacity(0.12) : palette.hairline,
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
    var activeColor: Color? = nil
    var size: CGFloat = Tokens.Control.sm
    var action: () -> Void

    @State private var hovered = false
    @EnvironmentObject var model: AppModel
    @Environment(\.colorScheme) var scheme
    @Environment(\.accessibilityReduceTransparency) var reduceTransparency
    @Environment(\.colorSchemeContrast) var contrast
    @Environment(\.isEnabled) var enabled

    var body: some View {
        let effective = model.effectiveColorScheme(system: scheme)
        let palette = model.palette(system: scheme, reduceTransparency: reduceTransparency, increasedContrast: contrast == .increased)
        let tint = activeColor ?? palette.accent

        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size <= 24 ? 11.5 : 13, weight: .medium))
                .foregroundStyle(active ? tint : (hovered ? palette.primaryInk : palette.secondaryInk))
                .frame(width: size, height: size)
                .background(
                    RoundedRectangle(cornerRadius: Tokens.Radius.xs, style: .continuous)
                        .fill(
                            active
                                ? tint.opacity(effective == .dark ? 0.20 : 0.12)
                                : (hovered ? (effective == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.055)) : .clear)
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

struct TagChip: View {
    let tag: String
    var active = false
    var action: (() -> Void)? = nil

    @EnvironmentObject var model: AppModel
    @Environment(\.colorScheme) var scheme
    @Environment(\.accessibilityReduceTransparency) var reduceTransparency
    @Environment(\.colorSchemeContrast) var contrast

    var body: some View {
        let effective = model.effectiveColorScheme(system: scheme)
        let palette = model.palette(system: scheme, reduceTransparency: reduceTransparency, increasedContrast: contrast == .increased)

        let label = Text("#\(tag)")
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(active ? Color.white : palette.accent)
            .padding(.horizontal, 7)
            .padding(.vertical, 2.5)
            .background(
                active ? palette.accent : palette.accent.opacity(effective == .dark ? 0.16 : 0.10),
                in: Capsule(style: .continuous)
            )

        if let action {
            Button(action: action) { label }.buttonStyle(.plain)
        } else {
            label
        }
    }
}

struct StatusPill: View {
    let text: String
    var accent = false
    var tint: Color? = nil

    @EnvironmentObject var model: AppModel
    @Environment(\.colorScheme) var scheme
    @Environment(\.accessibilityReduceTransparency) var reduceTransparency
    @Environment(\.colorSchemeContrast) var contrast

    var body: some View {
        let effective = model.effectiveColorScheme(system: scheme)
        let palette = model.palette(system: scheme, reduceTransparency: reduceTransparency, increasedContrast: contrast == .increased)
        let baseTint = tint ?? palette.accent

        Text(text)
            .font(.system(size: 11, weight: .semibold))
            .monospacedDigit()
            .lineLimit(1)
            .foregroundStyle(accent ? (effective == .dark ? Color.white.opacity(0.95) : baseTint) : palette.secondaryInk)
            .padding(.horizontal, 8)
            .frame(height: 22)
            .background(
                accent ? baseTint.opacity(effective == .dark ? 0.25 : 0.12) : palette.surface,
                in: Capsule(style: .continuous)
            )
            .overlay(
                Capsule(style: .continuous).strokeBorder(
                    accent ? baseTint.opacity(0.24) : palette.hairline,
                    lineWidth: contrast == .increased ? 1.0 : 0.5
                )
            )
    }
}

/// Renders inline Markdown (**bold**, *italic*, `code`, links) cleanly while preserving newlines.
struct MarkdownLineText: View {
    let text: String
    var fontSize: CGFloat = 14.5
    var color: Color
    var strikethrough: Bool = false

    var body: some View {
        if let attributed = try? AttributedString(
            markdown: text,
            options: AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        ) {
            Text(attributed)
                .font(.system(size: fontSize))
                .lineSpacing(5)
                .foregroundStyle(color)
                .strikethrough(strikethrough, color: color.opacity(0.7))
                .textSelection(.enabled)
        } else {
            Text(text)
                .font(.system(size: fontSize))
                .lineSpacing(5)
                .foregroundStyle(color)
                .strikethrough(strikethrough, color: color.opacity(0.7))
                .textSelection(.enabled)
        }
    }
}
