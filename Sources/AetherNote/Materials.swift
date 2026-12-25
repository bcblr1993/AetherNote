import AppKit
import SwiftUI

struct NativeGlassBackdrop: NSViewRepresentable {
    var radius: CGFloat = Tokens.Radius.window
    var tint: Color? = nil
    var clear: Bool = false

    func makeNSView(context: Context) -> NSView {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            let view = NSGlassEffectView()
            view.cornerRadius = radius
            view.style = clear ? .clear : .regular
            view.tintColor = tint.map { NSColor($0).withAlphaComponent(0.14) }
            return view
        }
        #endif
        let view = NSVisualEffectView()
        view.material = clear ? .hudWindow : .sidebar
        view.blendingMode = .behindWindow
        view.state = .active
        view.wantsLayer = true
        view.layer?.cornerRadius = radius
        view.layer?.cornerCurve = .continuous
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *), let glass = nsView as? NSGlassEffectView {
            glass.cornerRadius = radius
            glass.style = clear ? .clear : .regular
            glass.tintColor = tint.map { NSColor($0).withAlphaComponent(0.14) }
            return
        }
        #endif
        if let effect = nsView as? NSVisualEffectView {
            effect.material = clear ? .hudWindow : .sidebar
            effect.layer?.cornerRadius = radius
        }
    }
}

/// Groups adjacent glass controls using macOS 26+ GlassEffectContainer with clean fallback on macOS 14-15.
struct GlassGroup<Content: View>: View {
    var spacing: CGFloat = 8
    @ViewBuilder var content: () -> Content

    var body: some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) {
                content()
            }
        } else {
            content()
        }
        #else
        content()
        #endif
    }
}

/// Applies native SwiftUI Liquid Glass to a control or floating capsule with strict 4-tier fallback.
struct AdaptiveGlassFill<S: InsettableShape>: View {
    let shape: S
    let clear: Bool
    let tint: Color?
    let interactive: Bool
    @EnvironmentObject var model: AppModel
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.accessibilityReduceTransparency) var reduceTransparency
    @Environment(\.colorSchemeContrast) var contrast

    private var palette: Tokens.Palette {
        Tokens.Palette.resolve(
            material: model.preferences.material,
            colorScheme: colorScheme,
            reduceTransparency: reduceTransparency,
            increasedContrast: contrast == .increased
        )
    }

    var body: some View {
        if palette.usesGlassChrome {
            #if compiler(>=6.2)
            if #available(macOS 26.0, *) {
                ZStack {
                    if let tint {
                        shape.fill(tint)
                    } else if clear && colorScheme == .dark {
                        shape.fill(Color(white: 0.08, opacity: 0.56))
                    } else if clear {
                        shape.fill(Color.white.opacity(0.55))
                    }
                    Color.clear
                        .glassEffect(
                            clear ? .clear.interactive(interactive) : .regular.interactive(interactive),
                            in: shape
                        )
                }
                .overlay(
                    shape.strokeBorder(
                        contrast == .increased ? palette.strongBorder : Color.white.opacity(colorScheme == .dark ? 0.14 : 0.32),
                        lineWidth: contrast == .increased ? 1.2 : 0.5
                    )
                )
            } else {
                legacyMaterial
            }
            #else
            legacyMaterial
            #endif
        } else {
            shape.fill(tint ?? palette.elevated)
                .overlay(
                    shape.strokeBorder(
                        contrast == .increased ? palette.strongBorder : palette.hairline,
                        lineWidth: contrast == .increased ? 1.2 : 0.5
                    )
                )
        }
    }

    private var legacyMaterial: some View {
        ZStack {
            if clear {
                shape.fill(.ultraThinMaterial)
            } else {
                shape.fill(.regularMaterial)
            }
            if let tint {
                shape.fill(tint)
            }
        }
        .overlay(
            shape.strokeBorder(
                contrast == .increased ? palette.strongBorder : Color.white.opacity(colorScheme == .dark ? 0.18 : 0.35),
                lineWidth: contrast == .increased ? 1.2 : 0.5
            )
        )
    }
}

/// Top-level window shell supporting Liquid Glass, Warm Paper, Clean Paper, and Reduce Transparency.
struct WindowShell: ViewModifier {
    var radius: CGFloat = Tokens.Radius.window
    var clear: Bool = false
    var tint: Color? = nil
    @EnvironmentObject var model: AppModel
    @Environment(\.accessibilityReduceTransparency) var reduceTransparency
    @Environment(\.colorSchemeContrast) var contrast
    @Environment(\.colorScheme) var colorScheme

    private var effectiveScheme: ColorScheme {
        model.preferences.material == .glass ? colorScheme : .light
    }

    private var palette: Tokens.Palette {
        Tokens.Palette.resolve(
            material: model.preferences.material,
            colorScheme: effectiveScheme,
            reduceTransparency: reduceTransparency,
            increasedContrast: contrast == .increased
        )
    }

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .background {
                ZStack {
                    if palette.usesGlassChrome {
                        NativeGlassBackdrop(radius: radius, tint: tint, clear: clear)
                            .ignoresSafeArea()
                        LinearGradient(
                            colors: effectiveScheme == .dark
                                ? [Color(white: 0.06, opacity: clear ? 0.72 : 0.52), Color(white: 0.08, opacity: clear ? 0.80 : 0.62)]
                                : [Color.white.opacity(clear ? 0.56 : 0.42), Color.white.opacity(clear ? 0.68 : 0.52)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        .ignoresSafeArea()
                    } else {
                        shape.fill(palette.canvas).ignoresSafeArea()
                    }
                    if let tint {
                        LinearGradient(
                            colors: [tint.opacity(effectiveScheme == .dark ? 0.16 : 0.14), .clear],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        .ignoresSafeArea()
                    }
                }
            }
            .foregroundStyle(palette.primaryInk)
            .environment(\.colorScheme, effectiveScheme)
            .clipShape(shape)
            .overlay(
                shape.strokeBorder(
                    LinearGradient(
                        colors: effectiveScheme == .dark
                            ? [Color.white.opacity(contrast == .increased ? 0.44 : 0.20), Color.white.opacity(contrast == .increased ? 0.24 : 0.06)]
                            : [Color.black.opacity(contrast == .increased ? 0.42 : 0.10), Color.black.opacity(contrast == .increased ? 0.24 : 0.05)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: contrast == .increased ? 1.5 : 0.75
                )
            )
            .animation(model.reduceMotion ? nil : .easeInOut(duration: 0.20), value: tint)
    }
}

/// Hanging card or floating toolbar surface (keeps clear Liquid Glass separation on macOS 26/27).
struct NoteSurface: ViewModifier {
    var radius: CGFloat = Tokens.Radius.xl
    var tint: Color? = nil
    @EnvironmentObject var model: AppModel
    @Environment(\.accessibilityReduceTransparency) var reduceTransparency
    @Environment(\.colorSchemeContrast) var contrast
    @Environment(\.colorScheme) var colorScheme

    private var effectiveScheme: ColorScheme {
        model.preferences.material == .glass ? colorScheme : .light
    }

    private var palette: Tokens.Palette {
        Tokens.Palette.resolve(
            material: model.preferences.material,
            colorScheme: effectiveScheme,
            reduceTransparency: reduceTransparency,
            increasedContrast: contrast == .increased
        )
    }

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .background {
                ZStack {
                    if palette.usesGlassChrome {
                        AdaptiveGlassFill(
                            shape: shape,
                            clear: true,
                            tint: effectiveScheme == .dark
                                ? Color(white: 0.08, opacity: 0.68)
                                : Color.white.opacity(0.76),
                            interactive: false
                        )
                    } else {
                        shape.fill(palette.elevated)
                    }
                    if let tint {
                        LinearGradient(
                            colors: [
                                tint.opacity(effectiveScheme == .dark ? 0.26 : 0.22),
                                tint.opacity(effectiveScheme == .dark ? 0.06 : 0.05)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        .clipShape(shape)
                    }
                }
            }
            .foregroundStyle(palette.primaryInk)
            .environment(\.colorScheme, effectiveScheme)
            .clipShape(shape)
            .overlay(
                shape.strokeBorder(
                    contrast == .increased ? palette.strongBorder : (effectiveScheme == .dark ? Color.white.opacity(0.14) : Color.black.opacity(0.08)),
                    lineWidth: contrast == .increased ? 1.5 : 0.5
                )
            )
            .animation(model.reduceMotion ? nil : .easeInOut(duration: 0.20), value: tint)
    }
}

/// Single-layer matte reading container (never glass-on-glass).
struct InsetSurface: ViewModifier {
    var radius: CGFloat = Tokens.Radius.lg
    var selected: Bool = false
    var tint: Color? = nil
    @EnvironmentObject var model: AppModel
    @Environment(\.colorScheme) var scheme
    @Environment(\.accessibilityReduceTransparency) var reduceTransparency
    @Environment(\.colorSchemeContrast) var contrast

    private var palette: Tokens.Palette {
        Tokens.Palette.resolve(
            material: model.preferences.material,
            colorScheme: scheme,
            reduceTransparency: reduceTransparency,
            increasedContrast: contrast == .increased
        )
    }

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let fillColor: Color = {
            if let tint {
                return tint.opacity(selected ? palette.cardTintOpacity * 1.15 : palette.cardTintOpacity * 0.45)
            }
            return selected ? Color.accentColor.opacity(scheme == .dark ? 0.16 : 0.10) : palette.surface
        }()
        content
            .background(shape.fill(fillColor))
            .overlay(
                shape.strokeBorder(
                    selected ? (tint ?? Color.accentColor).opacity(0.55) : palette.hairline,
                    lineWidth: contrast == .increased ? 1.5 : (selected ? 1.0 : 0.5)
                )
            )
    }
}

struct HairlineDivider: View {
    var inset: CGFloat = 0
    @EnvironmentObject var model: AppModel
    @Environment(\.colorScheme) var scheme
    @Environment(\.accessibilityReduceTransparency) var reduceTransparency
    @Environment(\.colorSchemeContrast) var contrast

    var body: some View {
        let palette = Tokens.Palette.resolve(
            material: model.preferences.material,
            colorScheme: scheme,
            reduceTransparency: reduceTransparency,
            increasedContrast: contrast == .increased
        )
        Rectangle()
            .fill(palette.hairline)
            .frame(height: contrast == .increased ? 1.0 : 0.5)
            .padding(.horizontal, inset)
    }
}

struct GlassButton: ButtonStyle {
    var primary = false
    var compact = false
    var height: CGFloat = Tokens.Control.md
    func makeBody(configuration: Configuration) -> some View {
        GlassButtonBody(configuration: configuration, primary: primary, compact: compact, height: height)
    }
}

private struct GlassButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let primary: Bool
    let compact: Bool
    let height: CGFloat
    @State private var hovered = false
    @EnvironmentObject var model: AppModel
    @Environment(\.isEnabled) var enabled
    @Environment(\.colorScheme) var scheme
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @Environment(\.accessibilityReduceTransparency) var reduceTransparency
    @Environment(\.colorSchemeContrast) var contrast

    private var cornerRadius: CGFloat { height <= Tokens.Control.sm ? Tokens.Radius.xs : Tokens.Radius.sm }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let animate = !reduceMotion && !model.reduceMotion
        configuration.label
            .font(.system(size: 12, weight: primary ? .semibold : .medium))
            .foregroundStyle(primary ? Color.white : Color.primary)
            .padding(.horizontal, compact ? 0 : 12)
            .frame(minWidth: height, minHeight: height)
            .background {
                if primary {
                    shape.fill(Color.accentColor.opacity(hovered ? 0.94 : 1.0))
                        .overlay(
                            shape.fill(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.18), .clear],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                        )
                } else {
                    shape.fill(Color.primary.opacity(hovered ? (scheme == .dark ? 0.13 : 0.085) : (scheme == .dark ? 0.07 : 0.045)))
                }
            }
            .overlay(
                shape.strokeBorder(
                    primary
                        ? Color.white.opacity(contrast == .increased ? 0.45 : 0.14)
                        : Color.primary.opacity(contrast == .increased ? 0.45 : (scheme == .dark ? 0.10 : 0.08)),
                    lineWidth: contrast == .increased ? 1.2 : 0.5
                )
            )
            .brightness(configuration.isPressed ? -0.06 : 0)
            .opacity(enabled ? 1 : 0.38)
            .scaleEffect(configuration.isPressed && animate ? 0.975 : 1)
            .contentShape(shape)
            .onHover { hovered = $0 }
            .animation(animate ? Tokens.Motion.hover : nil, value: hovered)
    }
}

struct AccentButton: ButtonStyle {
    var height: CGFloat = Tokens.Control.md
    func makeBody(configuration: Configuration) -> some View {
        GlassButtonBody(configuration: configuration, primary: true, compact: false, height: height)
    }
}

struct StatusPill: View {
    let text: String
    var accent = false
    var tint: Color? = nil
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.colorSchemeContrast) var contrast

    var body: some View {
        let baseTint = tint ?? Color.accentColor
        HStack(spacing: 5) {
            if accent || tint != nil {
                Circle()
                    .fill(baseTint)
                    .frame(width: 6, height: 6)
            }
            Text(text)
                .font(.system(size: 11, weight: .semibold))
                .monospacedDigit()
                .lineLimit(1)
        }
        .foregroundStyle(
            accent
                ? (colorScheme == .dark ? Color.white.opacity(0.95) : baseTint)
                : (contrast == .increased ? Color.primary : Color.secondary)
        )
        .padding(.horizontal, 9)
        .frame(height: 24)
        .background(
            (accent ? baseTint.opacity(colorScheme == .dark ? 0.28 : 0.13) : Color.primary.opacity(colorScheme == .dark ? 0.09 : 0.055)),
            in: Capsule(style: .continuous)
        )
        .overlay(
            Capsule(style: .continuous).strokeBorder(
                accent ? baseTint.opacity(contrast == .increased ? 0.65 : 0.28) : Color.primary.opacity(contrast == .increased ? 0.45 : 0.06),
                lineWidth: contrast == .increased ? 1.0 : 0.5
            )
        )
    }
}

struct IconButton: View {
    let symbol: String
    let title: String
    var selected = false
    var size: CGFloat = Tokens.Control.md
    let action: () -> Void

    var body: some View {
        let radius: CGFloat = size <= Tokens.Control.sm ? Tokens.Radius.xs : Tokens.Radius.sm
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size <= Tokens.Control.sm ? 12 : 13, weight: .medium))
                .frame(width: size, height: size)
        }
        .buttonStyle(GlassButton(compact: true, height: size))
        .overlay(
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .strokeBorder(selected ? Color.accentColor : .clear, lineWidth: 1.5)
        )
        .help(title)
        .accessibilityLabel(title)
    }
}

struct CurrentWeekButton: View {
    @EnvironmentObject var model: AppModel
    var compact: Bool = false
    var body: some View {
        Button { model.returnToCurrentWeek() } label: {
            if compact {
                Text(model.l("thisWeek")).fixedSize()
            } else {
                Label(model.l("thisWeek"), systemImage: "arrow.uturn.backward").fixedSize()
            }
        }
        .buttonStyle(GlassButton(height: compact ? Tokens.Control.sm : Tokens.Control.md))
        .accessibilityIdentifier("return-current-week")
        .help(model.l("thisWeek"))
    }
}

extension View {
    func windowShell(radius: CGFloat = Tokens.Radius.window, clear: Bool = false, tint: Color? = nil) -> some View {
        modifier(WindowShell(radius: radius, clear: clear, tint: tint))
    }
    func noteSurface(radius: CGFloat = Tokens.Radius.xl, tint: Color? = nil) -> some View {
        modifier(NoteSurface(radius: radius, tint: tint))
    }
    func insetSurface(radius: CGFloat = Tokens.Radius.lg, selected: Bool = false, tint: Color? = nil) -> some View {
        modifier(InsetSurface(radius: radius, selected: selected, tint: tint))
    }
}
