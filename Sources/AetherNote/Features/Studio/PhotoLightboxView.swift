import AppKit
import SwiftUI
import AetherNoteCore

/// Fullscreen-overlay Liquid Glass Lightbox for inspecting local photo & screenshot attachments.
struct PhotoLightboxView: View {
    @EnvironmentObject var model: AppModel
    let filename: String
    let day: Day
    var onClose: () -> Void
    var onOpenDay: (Day) -> Void

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    private var palette: Tokens.Palette {
        model.palette(system: scheme, reduceTransparency: reduceTransparency, increasedContrast: contrast == .increased)
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.76)
                .ignoresSafeArea()
                .onTapGesture(perform: onClose)

            VStack(spacing: 14) {
                HStack(spacing: 10) {
                    Button {
                        onClose()
                        onOpenDay(day)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "calendar")
                            Text("\(model.editorialDate(day)) · \(day.rawValue)")
                                .monospacedDigit()
                        }
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.92))
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    Button {
                        if let img = model.attachments.image(for: filename) {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.writeObjects([img])
                            model.showToast(model.l("copied"))
                        }
                    } label: {
                        Label(model.l("copyImage"), systemImage: "doc.on.doc").fixedSize()
                    }
                    .buttonStyle(ActionPillButton(height: 26))

                    Button {
                        if let url = model.attachments.url(for: filename) {
                            NSWorkspace.shared.activateFileViewerSelecting([url])
                        }
                    } label: {
                        Label(model.l("revealFinder"), systemImage: "folder").fixedSize()
                    }
                    .buttonStyle(ActionPillButton(height: 26))

                    Button(action: onClose) {
                        Image(systemName: "xmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(Color.white)
                            .frame(width: 28, height: 28)
                            .background(Color.white.opacity(0.16), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .keyboardShortcut(.escape, modifiers: [])
                }
                .padding(.horizontal, 24)
                .padding(.top, 20)

                Spacer(minLength: 4)

                if let image = model.attachments.image(for: filename) {
                    Image(nsImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: Tokens.Radius.lg, style: .continuous))
                        .shadow(color: .black.opacity(0.45), radius: 28, y: 12)
                        .padding(.horizontal, 36)
                }

                Spacer(minLength: 20)
            }
        }
    }
}
