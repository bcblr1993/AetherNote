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
            view.tintColor = tint.map { NSColor($0).withAlphaComponent(0.12) }
            return view
        }
        #endif
        let view = NSVisualEffectView()
        view.material = clear ? .hudWindow : .popover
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
            glass.tintColor = tint.map { NSColor($0).withAlphaComponent(0.12) }
            return
        }
        #endif
        if let effect = nsView as? NSVisualEffectView {
            effect.material = clear ? .hudWindow : .popover
            effect.layer?.cornerRadius = radius
        }
    }
}

struct GlassGroup<Content: View>: View {
    var spacing: CGFloat = 8
    @ViewBuilder var content: () -> Content

    var body: some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) { content() }
        } else {
            content()
        }
        #else
        content()
        #endif
    }
}

struct AdaptiveGlassFill<S: InsettableShape>: View {
    let shape: S
    let clear: Bool
    let tint: Color?
    let interactive: Bool
    @EnvironmentObject var model: AppModel
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.accessibilityReduceTransparency) var reduceTransparency
    @Environment(\.colorSchemeContrast) var contrast

    private var effectiveScheme: ColorScheme { model.preferences.material == .glass ? colorScheme : .light }
    private var palette: Tokens.Palette {
        Tokens.Palette.resolve(
            material: model.preferences.material,
            colorScheme: effectiveScheme,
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
                    } else if effectiveScheme == .dark {
                        shape.fill(Color(red: 0.055, green: 0.055, blue: 0.065, opacity: clear ? 0.64 : 0.72))
                    } else {
                        shape.fill(Color.white.opacity(clear ? 0.72 : 0.80))
                    }
                    Color.clear
                        .glassEffect(
                            clear ? .clear.interactive(interactive) : .regular.interactive(interactive),
                            in: shape
                        )
                }
                .overlay(
                    shape.strokeBorder(
                        contrast == .increased
                            ? palette.strongBorder
                            : (effectiveScheme == .dark ? Color.white.opacity(0.14) : Color.black.opacity(0.08)),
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
            if clear { shape.fill(.ultraThinMaterial) } else { shape.fill(.regularMaterial) }
            if let tint { shape.fill(tint) }
        }
        .overlay(
            shape.strokeBorder(
                contrast == .increased ? palette.strongBorder : Color.white.opacity(effectiveScheme == .dark ? 0.16 : 0.35),
                lineWidth: contrast == .increased ? 1.2 : 0.5
            )
        )
    }
}

struct SheetShell: ViewModifier {
    var radius: CGFloat = Tokens.Radius.window
    var tint: Color? = nil
    var showBorder: Bool = true
    @EnvironmentObject var model: AppModel
    @Environment(\.accessibilityReduceTransparency) var reduceTransparency
    @Environment(\.colorSchemeContrast) var contrast
    @Environment(\.colorScheme) var colorScheme

    private var effectiveScheme: ColorScheme { model.preferences.material == .glass ? colorScheme : .light }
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
                        NativeGlassBackdrop(radius: radius, tint: tint, clear: false).ignoresSafeArea()
                        shape.fill(palette.canvas).ignoresSafeArea()
                    } else {
                        shape.fill(palette.canvas).ignoresSafeArea()
                    }
                    if let tint {
                        LinearGradient(
                            colors: [tint.opacity(palette.dayWashOpacity), .clear],
                            startPoint: .top,
                            endPoint: UnitPoint(x: 0.5, y: 0.38)
                        )
                        .ignoresSafeArea()
                        .allowsHitTesting(false)
                    }
                }
            }
            .foregroundStyle(palette.primaryInk)
            .environment(\.colorScheme, effectiveScheme)
            .clipShape(shape)
            .overlay {
                if showBorder {
                    shape.strokeBorder(
                        LinearGradient(
                            colors: effectiveScheme == .dark
                                ? [Color.white.opacity(contrast == .increased ? 0.44 : 0.18), Color.white.opacity(contrast == .increased ? 0.24 : 0.06)]
                                : [Color.black.opacity(contrast == .increased ? 0.42 : 0.10), Color.black.opacity(contrast == .increased ? 0.24 : 0.05)],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: contrast == .increased ? 1.5 : 0.75
                    )
                }
            }
            .animation(model.reduceMotion ? nil : .easeInOut(duration: 0.22), value: tint)
    }
}

struct NoteSurface: ViewModifier {
    var radius: CGFloat = Tokens.Radius.xl
    var tint: Color? = nil
    @EnvironmentObject var model: AppModel
    @Environment(\.accessibilityReduceTransparency) var reduceTransparency
    @Environment(\.colorSchemeContrast) var contrast
    @Environment(\.colorScheme) var colorScheme

    private var effectiveScheme: ColorScheme { model.preferences.material == .glass ? colorScheme : .light }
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
                        AdaptiveGlassFill(shape: shape, clear: true, tint: nil, interactive: false)
                    } else {
                        shape.fill(palette.elevated)
                    }
                    if let tint {
                        LinearGradient(
                            colors: [
                                tint.opacity(effectiveScheme == .dark ? 0.24 : 0.16),
                                tint.opacity(effectiveScheme == .dark ? 0.04 : 0.03)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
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
                    contrast == .increased ? palette.strongBorder : palette.hairline,
                    lineWidth: contrast == .increased ? 1.5 : 0.5
                )
            )
            .animation(model.reduceMotion ? nil : .easeInOut(duration: 0.20), value: tint)
    }
}

struct InsetSurface: ViewModifier {
    var radius: CGFloat = Tokens.Radius.lg
    var selected: Bool = false
    var tint: Color? = nil
    @EnvironmentObject var model: AppModel
    @Environment(\.colorScheme) var scheme
    @Environment(\.accessibilityReduceTransparency) var reduceTransparency
    @Environment(\.colorSchemeContrast) var contrast

    private var effectiveScheme: ColorScheme { model.preferences.material == .glass ? scheme : .light }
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
        let fill: Color = {
            if let tint { return tint.opacity(selected ? 0.18 : 0.08) }
            return selected ? Color.accentColor.opacity(effectiveScheme == .dark ? 0.16 : 0.10) : palette.surface
        }()
        content
            .background(shape.fill(fill))
            .overlay(
                shape.strokeBorder(
                    selected ? (tint ?? Color.accentColor).opacity(0.55) : palette.hairline,
                    lineWidth: contrast == .increased ? 1.5 : (selected ? 1.0 : 0.5)
                )
            )
    }
}

extension View {
    func sheetShell(radius: CGFloat = Tokens.Radius.window, tint: Color? = nil, showBorder: Bool = true) -> some View {
        modifier(SheetShell(radius: radius, tint: tint, showBorder: showBorder))
    }
    func noteSurface(radius: CGFloat = Tokens.Radius.xl, tint: Color? = nil) -> some View {
        modifier(NoteSurface(radius: radius, tint: tint))
    }
    func insetSurface(radius: CGFloat = Tokens.Radius.lg, selected: Bool = false, tint: Color? = nil) -> some View {
        modifier(InsetSurface(radius: radius, selected: selected, tint: tint))
    }
}
