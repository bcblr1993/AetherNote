import SwiftUI
import AppKit
import ServiceManagement
import AetherNoteCore

enum SettingsTab: String, CaseIterable, Identifiable {
    case clothesline
    case appearance
    case reminders
    case data
    case updates

    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .clothesline: return "rectangle.topthird.inset.filled"
        case .appearance: return "paintpalette"
        case .reminders: return "bell.badge"
        case .data: return "lock.shield"
        case .updates: return "arrow.triangle.2.circlepath"
        }
    }
    var titleKey: String {
        switch self {
        case .clothesline: return "clothesline"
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

    @State private var selectedTab: SettingsTab = .clothesline
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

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

    var body: some View {
        HStack(spacing: 0) {
            // Native Sidebar
            VStack(alignment: .leading, spacing: 6) {
                Spacer().frame(height: 44)

                Text(model.l("settings"))
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(palette.primaryInk)
                    .padding(.horizontal, 14)
                    .padding(.bottom, 6)

                ForEach(SettingsTab.allCases) { tab in
                    sidebarTabRow(tab)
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
            .frame(width: 196)
            .background(palette.sidebar)

            Rectangle()
                .fill(palette.hairline)
                .frame(width: contrast == .increased ? 1 : 0.5)

            // Focused Right Content Pane
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline) {
                    Text(model.l(selectedTab.titleKey))
                        .font(.system(size: 20, weight: .semibold, design: .rounded))
                        .foregroundStyle(palette.primaryInk)
                    Spacer()
                }
                .padding(.horizontal, 28)
                .padding(.top, 26)
                .padding(.bottom, 14)

                HairlineDivider(inset: 28)

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        switch selectedTab {
                        case .clothesline:
                            clotheslinePane
                        case .appearance:
                            appearancePane
                        case .reminders:
                            remindersPane
                        case .data:
                            dataPane
                        case .updates:
                            updatesPane
                        }
                    }
                    .padding(.horizontal, 28)
                    .padding(.vertical, 20)
                }

                if let toast = model.toast {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.circle.fill").font(.system(size: 12)).foregroundStyle(Color.accentColor)
                        Text(toast).font(.system(size: 12, weight: .medium)).foregroundStyle(palette.primaryInk)
                    }
                    .padding(.horizontal, 28)
                    .padding(.bottom, 14)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(palette.canvas)
        }
        .toggleStyle(.switch)
        .controlSize(.small)
        .windowShell(radius: Tokens.Radius.window)
        .ignoresSafeArea()
        .frame(minWidth: 640, minHeight: 500)
        .onAppear { launchAtLogin = SMAppService.mainApp.status == .enabled }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }

    private func sidebarTabRow(_ tab: SettingsTab) -> some View {
        let active = selectedTab == tab
        return Button { selectedTab = tab } label: {
            HStack(spacing: 9) {
                Image(systemName: tab.symbol)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(active ? Color.accentColor : palette.secondaryInk)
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
                RoundedRectangle(cornerRadius: Tokens.Radius.xs, style: .continuous)
                    .fill(active ? palette.elevated : .clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Tokens.Radius.xs, style: .continuous)
                    .strokeBorder(active ? palette.hairline : .clear, lineWidth: 0.5)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 10)
    }

    // MARK: - Panes

    private var clotheslinePane: some View {
        VStack(alignment: .leading, spacing: 16) {
            settingsCard {
                settingToggle("lineEnabled", value: $model.preferences.lineEnabled)
                Text(model.l("lineControlHint"))
                    .font(.system(size: 11.5))
                    .foregroundStyle(palette.secondaryInk)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                HairlineDivider()
                settingToggle("edge", value: $model.preferences.edgeReveal)
                    .disabled(!model.preferences.lineEnabled)
                Text(model.l("edgeHint"))
                    .font(.system(size: 11.5))
                    .foregroundStyle(palette.secondaryInk)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                HairlineDivider()
                settingToggle("weekend", value: $model.preferences.showWeekends)
            }

            settingsCard {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(model.l("tidy"))
                            .font(.system(size: 13, weight: .medium))
                        Text(model.weekLabel)
                            .font(.system(size: 11.5))
                            .monospacedDigit()
                            .foregroundStyle(palette.secondaryInk)
                    }
                    Spacer()
                    Button { model.tidy() } label: {
                        Label(model.l("tidy"), systemImage: "sparkles").fixedSize()
                    }
                    .buttonStyle(GlassButton(height: Tokens.Control.sm))
                    .help(model.l("tidyHint"))
                    .accessibilityIdentifier("tidy-line-settings")
                }
            }

            settingsCard {
                Text(model.l("shortcut"))
                    .font(.system(size: 11.5))
                    .foregroundStyle(palette.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var appearancePane: some View {
        VStack(alignment: .leading, spacing: 16) {
            settingsCard {
                HStack(spacing: 12) {
                    Text(model.l("language"))
                        .font(.system(size: 13, weight: .medium))
                    Spacer()
                    Picker(model.l("language"), selection: $model.preferences.language) {
                        ForEach(Language.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 310)
                }
            }

            settingsCard {
                Text(model.l("theme"))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(palette.secondaryInk)

                HStack(spacing: 10) {
                    ForEach(MaterialStyle.allCases) { style in
                        materialTile(style)
                    }
                }

                HairlineDivider()
                settingToggle("motion", value: $model.preferences.motion)
            }
        }
    }

    private func materialTile(_ style: MaterialStyle) -> some View {
        let selected = model.preferences.material == style
        return Button { model.preferences.material = style } label: {
            VStack(spacing: 8) {
                // Visual preview swatch with concentric corners (10pt outer - 3pt inset = 7pt inner)
                ZStack {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(
                            style == .glass
                                ? AnyShapeStyle(LinearGradient(colors: [Color(white: 0.22), Color(white: 0.12)], startPoint: .topLeading, endPoint: .bottomTrailing))
                                : style == .paper
                                    ? AnyShapeStyle(Color(red: 0.98, green: 0.96, blue: 0.91))
                                    : AnyShapeStyle(Color.white)
                        )
                    Image(systemName: style == .glass ? "drop.halffull" : style == .paper ? "doc.text" : "square")
                        .font(.system(size: 18, weight: .light))
                        .foregroundStyle(style == .glass ? Color.white.opacity(0.9) : Color(white: 0.2))
                }
                .frame(height: 52)
                .padding(3)
                .overlay(
                    RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous)
                        .strokeBorder(selected ? Color.accentColor : palette.hairline, lineWidth: selected ? 1.5 : 0.5)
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
        VStack(alignment: .leading, spacing: 16) {
            settingsCard {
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
                        .buttonStyle(GlassButton(height: Tokens.Control.sm))
                }
            }
        }
    }

    private var dataPane: some View {
        VStack(alignment: .leading, spacing: 16) {
            settingsCard {
                Text(model.l("localInfo"))
                    .font(.system(size: 11.5))
                    .foregroundStyle(palette.secondaryInk)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)

                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) {
                        Button(model.l("openData")) { NSWorkspace.shared.open(model.disk.directory) }
                            .buttonStyle(GlassButton(height: Tokens.Control.sm)).fixedSize()
                        Button(model.l("backup")) { model.exportBackup() }
                            .buttonStyle(GlassButton(height: Tokens.Control.sm)).fixedSize()
                        Button(model.l("restore")) { model.importBackup() }
                            .buttonStyle(GlassButton(height: Tokens.Control.sm)).fixedSize()
                            .accessibilityIdentifier("restore-backup")
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            Button(model.l("openData")) { NSWorkspace.shared.open(model.disk.directory) }
                                .buttonStyle(GlassButton(height: Tokens.Control.sm)).fixedSize()
                            Button(model.l("backup")) { model.exportBackup() }
                                .buttonStyle(GlassButton(height: Tokens.Control.sm)).fixedSize()
                        }
                        Button(model.l("restore")) { model.importBackup() }
                            .buttonStyle(GlassButton(height: Tokens.Control.sm)).fixedSize()
                            .accessibilityIdentifier("restore-backup")
                    }
                }
            }

            settingsCard {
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
        VStack(alignment: .leading, spacing: 16) {
            settingsCard {
                HStack(spacing: 14) {
                    Image(nsImage: NSApp.applicationIconImage)
                        .resizable()
                        .frame(width: 48, height: 48)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("AetherNote")
                            .font(.system(size: 16, weight: .semibold, design: .rounded))
                        Text("\(model.l("version")) \(AppUpdates.version)")
                            .font(.system(size: 12))
                            .monospacedDigit()
                            .foregroundStyle(palette.secondaryInk)
                    }
                    Spacer()
                    Button(model.l("checkUpdates")) { updates.check() }
                        .buttonStyle(AccentButton(height: Tokens.Control.md))
                        .disabled(!updates.canCheck)
                }
                HairlineDivider()
                Text(model.l("updateInfo"))
                    .font(.system(size: 11.5))
                    .foregroundStyle(palette.secondaryInk)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: - Helpers

    private func settingToggle(_ key: String, value: Binding<Bool>) -> some View {
        HStack(spacing: 16) {
            Text(model.l(key))
                .font(.system(size: 13, weight: .medium))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Toggle(model.l(key), isOn: value).labelsHidden().accessibilityLabel(model.l(key))
        }
    }

    private func settingsCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12, content: content)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .insetSurface(radius: Tokens.Radius.lg)
    }
}
