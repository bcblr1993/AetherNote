import AppKit
import SwiftUI

struct NativeSidebarGlass: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            let view = NSGlassEffectView()
            view.style = .regular
            return view
        }
        #endif
        let view = NSVisualEffectView()
        view.material = .sidebar
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }
    func updateNSView(_ nsView: NSView, context: Context) {}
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

struct InsetCard: ViewModifier {
    var radius: CGFloat = Tokens.Radius.lg
    var selected: Bool = false
    var tint: Color? = nil
    @EnvironmentObject var model: AppModel
    @Environment(\.colorScheme) var scheme
    @Environment(\.accessibilityReduceTransparency) var reduceTransparency
    @Environment(\.colorSchemeContrast) var contrast

    private var effectiveScheme: ColorScheme { model.effectiveColorScheme(system: scheme) }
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
            if let tint { return tint.opacity(selected ? 0.16 : 0.07) }
            return selected ? palette.accent.opacity(effectiveScheme == .dark ? 0.16 : 0.10) : palette.surface
        }()
        content
            .background(shape.fill(fill))
            .overlay(
                shape.strokeBorder(
                    selected ? (tint ?? palette.accent).opacity(0.50) : palette.hairline,
                    lineWidth: contrast == .increased ? 1.5 : (selected ? 1.0 : 0.5)
                )
            )
    }
}

extension View {
    func insetSurface(radius: CGFloat = Tokens.Radius.lg, selected: Bool = false, tint: Color? = nil) -> some View {
        modifier(InsetCard(radius: radius, selected: selected, tint: tint))
    }
}
