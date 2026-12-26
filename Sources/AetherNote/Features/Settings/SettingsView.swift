import SwiftUI
import AppKit
import ServiceManagement
import AetherNoteCore

enum SettingsTab: String, CaseIterable, Identifiable {
    case appearance
    case reminders
    case data
    case updates

    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .appearance: return "paintpalette"
        case .reminders: return "bell.badge"
        case .data: return "externaldrive"
        case .updates: return "arrow.triangle.2.circlepath"
        }
    }
    var titleKey: String {
        switch self {
        case .appearance: return "appearance"
        case .reminders: return "reminders"
        case .data: return "data"
        case .updates: return "appUpdates"
        }
    }
}

struct SettingsView: View {
    @EnvironmentObject var model: AppModel
    @ObservedObject var updates: AppUpdates
    var previewReminder: () -> Void

    @State private var selectedTab: SettingsTab = .appearance
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    private var effectiveScheme: ColorScheme { model.effectiveColorScheme(system: scheme) }
    private var palette: Tokens.Palette {
        model.palette(system: scheme, reduceTransparency: reduceTransparency, increasedContrast: contrast == .increased)
    }

    var body: some View {
        HStack(spacing: 0) {
            sidebar
                .frame(width: 192)
                .background {
                    if palette.usesGlass { NativeSidebarGlass().ignoresSafeArea() }
                    palette.sidebar.ignoresSafeArea()
                }

            Rectangle()
                .fill(palette.hairline)
                .frame(width: contrast == .increased ? 1 : 0.5)

            VStack(alignment: .leading, spacing: 0) {
                Text(model.l(selectedTab.titleKey))
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundStyle(palette.primaryInk)
                    .padding(.horizontal, 28)
                    .padding(.top, 26)
                    .padding(.bottom, 14)

                HairlineDivider(inset: 28)

                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        switch selectedTab {
                        case .appearance: appearancePane
                        case .reminders: remindersPane
                        case .data: dataPane
                        case .updates: updatesPane
                        }
                    }
                    .padding(.horizontal, 28)
                    .padding(.vertical, 20)
                }

                if let toast = model.toast {
                    Text(toast)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(palette.accent)
                        .padding(.horizontal, 28)
                        .padding(.bottom, 14)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(palette.canvas.ignoresSafeArea())
        }
        .toggleStyle(.switch)
        .controlSize(.small)
        .foregroundStyle(palette.primaryInk)
        .environment(\.colorScheme, effectiveScheme)
        .frame(minWidth: 640, minHeight: 500)
        .onAppear { launchAtLogin = SMAppService.mainApp.status == .enabled }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 4) {
            Spacer().frame(height: 42)
            ForEach(SettingsTab.allCases) { tab in
                let active = selectedTab == tab
                Button { selectedTab = tab } label: {
                    HStack(spacing: 9) {
                        Image(systemName: tab.symbol)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(active ? palette.accent : palette.secondaryInk)
                            .frame(width: 18)
                        Text(model.l(tab.titleKey))
                            .font(.system(size: 12.5, weight: active ? .semibold : .medium))
                            .foregroundStyle(active ? palette.primaryInk : palette.secondaryInk)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 10)
                    .frame(height: 32)
                    .background(
                        RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous)
                            .fill(active ? palette.accent.opacity(effectiveScheme == .dark ? 0.18 : 0.11) : .clear)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 10)
            }

            Spacer()

            HStack {
                Text("AetherNote")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(palette.secondaryInk)
                Spacer()
                StatusPill(text: "v\(AppUpdates.version)")
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 14)
        }
    }

    private var appearancePane: some View {
        VStack(alignment: .leading, spacing: 16) {
            card {
                VStack(alignment: .leading, spacing: 10) {
                    Text(model.l("language"))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(palette.secondaryInk)
                    Picker(model.l("language"), selection: $model.preferences.language) {
                        ForEach(Language.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(maxWidth: .infinity)
                }

                HairlineDivider()

                VStack(alignment: .leading, spacing: 10) {
                    Text(model.l("colorSchemeLabel"))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(palette.secondaryInk)
                    Picker(model.l("colorSchemeLabel"), selection: $model.preferences.appearance) {
                        Text(model.l("appearanceSystem")).tag(AppearanceMode.system)
                        Text(model.l("appearanceLight")).tag(AppearanceMode.light)
                        Text(model.l("appearanceDark")).tag(AppearanceMode.dark)
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .disabled(model.preferences.material != .glass)
                    .frame(maxWidth: .infinity)
                }
            }

            card {
                Text(model.l("theme"))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(palette.secondaryInk)
                HStack(spacing: 10) {
                    ForEach(MaterialStyle.allCases) { style in
                        materialTile(style)
                    }
                }
                HairlineDivider()
                settingToggle("showMenuBar", value: $model.preferences.showMenuBarIcon)
                HairlineDivider()
                settingToggle("motion", value: $model.preferences.motion)
            }

            card {
                Text(model.l("shortcut"))
                    .font(.system(size: 11.5))
                    .foregroundStyle(palette.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func materialTile(_ style: MaterialStyle) -> some View {
        let selected = model.preferences.material == style
        return Button { model.preferences.material = style } label: {
            VStack(spacing: 7) {
                ZStack {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(
                            style == .glass
                                ? AnyShapeStyle(LinearGradient(colors: [Color(red: 0.10, green: 0.12, blue: 0.18), Color(red: 0.06, green: 0.07, blue: 0.10)], startPoint: .topLeading, endPoint: .bottomTrailing))
                                : style == .paper
                                    ? AnyShapeStyle(Color(red: 0.990, green: 0.980, blue: 0.955))
                                    : AnyShapeStyle(Color.white)
                        )
                    Image(systemName: style == .glass ? "drop.halffull" : style == .paper ? "doc.text" : "square")
                        .font(.system(size: 17, weight: .light))
                        .foregroundStyle(style == .glass ? Color.white.opacity(0.92) : Color(white: 0.2))
                }
                .frame(height: 48)
                .padding(3)
                .overlay(
                    RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous)
                        .strokeBorder(selected ? palette.accent : palette.hairline, lineWidth: selected ? 1.5 : 0.5)
                )
                Text(model.l(style.rawValue))
                    .font(.system(size: 11.5, weight: selected ? .semibold : .medium))
                    .foregroundStyle(selected ? palette.primaryInk : palette.secondaryInk)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var remindersPane: some View {
        card {
            settingToggle("hourly", value: $model.preferences.reminders)
            Text(model.l("reminderInfo"))
                .font(.system(size: 11.5))
                .foregroundStyle(palette.secondaryInk)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
            HairlineDivider()
            HStack {
                Spacer()
                Button(model.l("previewReminder"), action: previewReminder)
                    .buttonStyle(ActionPillButton(height: Tokens.Control.sm))
            }
        }
    }

    private var dataPane: some View {
        VStack(alignment: .leading, spacing: 16) {
            card {
                Text(model.l("localInfo"))
                    .font(.system(size: 11.5))
                    .foregroundStyle(palette.secondaryInk)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) {
                        Button(model.l("openData")) { model.openDataFolder() }.buttonStyle(ActionPillButton(height: Tokens.Control.sm)).fixedSize()
                        Button(model.l("export")) { model.exportAllMarkdown() }.buttonStyle(ActionPillButton(height: Tokens.Control.sm)).fixedSize()
                        Button(model.l("backup")) { model.exportBackup() }.buttonStyle(ActionPillButton(height: Tokens.Control.sm)).fixedSize()
                        Button(model.l("restore")) { model.importBackup() }.buttonStyle(ActionPillButton(height: Tokens.Control.sm)).fixedSize().accessibilityIdentifier("restore-backup")
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            Button(model.l("openData")) { model.openDataFolder() }.buttonStyle(ActionPillButton(height: Tokens.Control.sm)).fixedSize()
                            Button(model.l("export")) { model.exportAllMarkdown() }.buttonStyle(ActionPillButton(height: Tokens.Control.sm)).fixedSize()
                        }
                        HStack(spacing: 8) {
                            Button(model.l("backup")) { model.exportBackup() }.buttonStyle(ActionPillButton(height: Tokens.Control.sm)).fixedSize()
                            Button(model.l("restore")) { model.importBackup() }.buttonStyle(ActionPillButton(height: Tokens.Control.sm)).fixedSize().accessibilityIdentifier("restore-backup")
                        }
                    }
                }
            }
            card {
                settingToggle("launch", value: $launchAtLogin).onChange(of: launchAtLogin) { _, value in
                    do {
                        if value { try SMAppService.mainApp.register() }
                        else { try SMAppService.mainApp.unregister() }
                    } catch {
                        model.errorMessage = error.localizedDescription
                        launchAtLogin = SMAppService.mainApp.status == .enabled
                    }
                }
            }
        }
    }

    private var updatesPane: some View {
        card {
            HStack(spacing: 14) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 48, height: 48)
                VStack(alignment: .leading, spacing: 3) {
                    Text("AetherNote").font(.system(size: 16, weight: .semibold, design: .rounded))
                    Text("\(model.l("version")) \(AppUpdates.version)").font(.system(size: 12)).monospacedDigit().foregroundStyle(palette.secondaryInk)
                }
                Spacer()
                Button(model.l("checkUpdates")) { updates.check() }
                    .buttonStyle(ActionPillButton(primary: true, height: Tokens.Control.md))
                    .disabled(!updates.canCheck)
            }
            HairlineDivider()
            Text(model.l("updateInfo"))
                .font(.system(size: 11.5)).foregroundStyle(palette.secondaryInk).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func settingToggle(_ key: String, value: Binding<Bool>) -> some View {
        HStack(spacing: 16) {
            Text(model.l(key)).font(.system(size: 13, weight: .medium)).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Toggle(model.l(key), isOn: value).labelsHidden().accessibilityLabel(model.l(key))
        }
    }

    private func card<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12, content: content)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .insetSurface(radius: Tokens.Radius.lg)
    }
}
