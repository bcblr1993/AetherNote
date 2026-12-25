import SwiftUI
import AetherNoteCore

/// Instant Tot-inspired Menu Bar Popover: click menubar icon or press ⌃⌥N to write right away.
struct MenuBarNotebookView: View {
    @EnvironmentObject var model: AppModel
    var close: () -> Void = {}
    var openNotebook: (Day) -> Void = { _ in }
    var openClothesline: () -> Void = {}
    var openSettings: () -> Void = {}

    @State private var editing: Entry?
    @State private var editText = ""

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    private var effectiveScheme: ColorScheme { model.preferences.material == .glass ? colorScheme : .light }
    private var palette: Tokens.Palette {
        Tokens.Palette.resolve(
            material: model.preferences.material,
            colorScheme: effectiveScheme,
            reduceTransparency: reduceTransparency,
            increasedContrast: contrast == .increased
        )
    }

    private var day: Day { model.activeDay }
    private var tint: Color { model.dayColor(day).tint }

    var body: some View {
        VStack(spacing: 0) {
            // Compact 7-Dot Week Rail
            WeekDotStripView(compact: true) { target in
                editing = nil
                model.selectDay(target, switchToDayMode: true)
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)
            .padding(.bottom, 8)

            HairlineDivider(inset: 16)

            // Direct Borderless Inline Day Page
            DaySheetView(
                day: day,
                compact: true,
                editing: $editing,
                editText: $editText,
                onCancelWindow: close
            )

            // Undo Banner inside Popover
            if model.pendingUndo != nil {
                HStack(spacing: 8) {
                    Text(model.l("entryDeleted"))
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(palette.primaryInk)
                    Spacer()
                    Button(model.l("undo")) { _ = model.undoDelete() }
                        .buttonStyle(SubtleButton(primary: true, height: 22, accentTint: tint))
                        .keyboardShortcut("z", modifiers: .command)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(palette.surface)
            }

            HairlineDivider()

            // Minimal Utility Footer
            HStack(spacing: 6) {
                GhostIconButton(symbol: "chevron.left", title: model.l("previous"), size: 24) {
                    model.navigateWeek(-1)
                }
                Button(model.weekLabel) {
                    model.returnToCurrentWeek()
                    model.selectDay(model.today, switchToDayMode: true)
                }
                .buttonStyle(.plain)
                .font(.system(size: 11, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(palette.tertiaryInk)
                .help(model.l("thisWeek"))
                GhostIconButton(symbol: "chevron.right", title: model.l("next"), size: 24) {
                    model.navigateWeek(1)
                }

                Spacer()

                if model.preferences.lineEnabled {
                    GhostIconButton(symbol: "line.3.horizontal.decrease", title: model.l("show"), size: 26, action: openClothesline)
                }
                GhostIconButton(symbol: "arrow.up.left.and.arrow.down.right", title: model.l("openWorkspace"), size: 26) {
                    openNotebook(day)
                }
                .keyboardShortcut("o", modifiers: .command)
                GhostIconButton(symbol: "gearshape", title: model.l("settings"), size: 26, action: openSettings)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(palette.chrome)
        }
        .frame(width: 392, height: 460)
        .sheetShell(radius: Tokens.Radius.floating, tint: tint, showBorder: true)
        .onChange(of: editing?.id) { _, _ in model.hasUnsavedEdit = editing != nil && editText != editing?.text }
        .onChange(of: editText) { _, _ in model.hasUnsavedEdit = editing != nil && editText != editing?.text }
        .onDisappear { model.hasUnsavedEdit = false }
    }
}
