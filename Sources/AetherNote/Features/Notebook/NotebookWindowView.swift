import SwiftUI
import AetherNoteCore

/// Primary Notebook window: serene single-sheet layout with Tot-inspired 7-dot week rail, inline writing, ⌘F search, and ⌘E week digest.
struct NotebookWindowView: View {
    @EnvironmentObject var model: AppModel
    var close: () -> Void = {}
    var showLine: (Day) -> Void = { _ in }
    var openSettings: () -> Void = {}
    var canLeaveDay: () -> Bool = { true }

    @State private var editing: Entry?
    @State private var editText = ""
    @State private var showSearch = false
    @State private var searchQuery = ""
    @State private var showDatePicker = false
    @State private var jumpDate = Date()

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
    private var activeTint: Color { model.dayColor(day).tint }

    var body: some View {
        ZStack(alignment: .top) {
            VStack(spacing: 0) {
                topBar
                WeekDotStripView(compact: false, onSelectDay: switchToDay)
                    .padding(.horizontal, 28)
                    .padding(.bottom, 10)
                HairlineDivider(inset: 28)

                if model.sheetMode == .day {
                    DaySheetView(
                        day: day,
                        compact: false,
                        editing: $editing,
                        editText: $editText,
                        onCancelWindow: handleEscape
                    )
                } else {
                    WeekSummarySheet(onSelectDay: switchToDay)
                }
            }

            // Floating Search Command Palette (⌘F)
            if showSearch {
                Color.black.opacity(effectiveScheme == .dark ? 0.32 : 0.10)
                    .ignoresSafeArea()
                    .onTapGesture { showSearch = false }

                SearchOverlayView(
                    query: $searchQuery,
                    isPresented: $showSearch,
                    onPickDay: switchToDay
                )
                .padding(.horizontal, 36)
                .padding(.top, 52)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            // Bottom Floating Undo / Toast Feedback
            VStack {
                Spacer()
                feedbackBanner
                    .padding(.bottom, 18)
            }
            .allowsHitTesting(model.pendingUndo != nil)
        }
        .sheetShell(radius: Tokens.Radius.window, tint: model.sheetMode == .day ? activeTint : nil)
        .ignoresSafeArea()
        .frame(minWidth: 520, minHeight: 520)
        .background { keyboardShortcuts }
        .onChange(of: editing?.id) { _, _ in updateEditingState() }
        .onChange(of: editText) { _, _ in updateEditingState() }
        .onChange(of: model.activeDay) { _, _ in
            editing = nil
            editText = ""
            model.hasUnsavedEdit = false
        }
        .onDisappear { model.hasUnsavedEdit = false }
        .onKeyPress(.escape) {
            if handleEscapeHandled() { return .handled }
            return .ignored
        }
    }

    // MARK: - Minimal Unified Top Bar

    private var topBar: some View {
        HStack(spacing: 6) {
            // Space for macOS traffic lights
            Spacer().frame(width: 68)

            GhostIconButton(symbol: "chevron.left", title: model.l("previous"), size: 26) {
                model.navigateWeek(-1)
            }

            Button {
                jumpDate = model.week.date() ?? model.now
                showDatePicker.toggle()
            } label: {
                Text(model.weekLabel)
                    .font(.system(size: 12, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(palette.secondaryInk)
                    .padding(.horizontal, 8)
                    .frame(height: 26)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(model.l("jumpToDate"))
            .popover(isPresented: $showDatePicker, arrowEdge: .bottom) {
                datePickerPopover
            }

            GhostIconButton(symbol: "chevron.right", title: model.l("next"), size: 26) {
                model.navigateWeek(1)
            }

            if !model.isCurrentWeek {
                CurrentWeekButton()
            }

            Spacer(minLength: 8)

            GhostIconButton(symbol: "magnifyingglass", title: model.l("search"), active: showSearch, size: 28) {
                withAnimation(model.reduceMotion ? nil : Tokens.Motion.hover) { showSearch.toggle() }
            }

            GhostIconButton(
                symbol: model.sheetMode == .week ? "text.alignleft" : "doc.plaintext",
                title: model.l(model.sheetMode == .week ? "dayTab" : "review"),
                active: model.sheetMode == .week,
                size: 28
            ) {
                toggleMode()
            }
            .accessibilityIdentifier("toggle-week-digest")

            if model.preferences.lineEnabled {
                GhostIconButton(symbol: "line.3.horizontal.decrease", title: model.l("show"), size: 28) {
                    showLine(day)
                }
                .accessibilityIdentifier("back-to-week")
            }

            GhostIconButton(symbol: "gearshape", title: model.l("settings"), size: 28, action: openSettings)
        }
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 10)
    }

    @ViewBuilder
    private var feedbackBanner: some View {
        if model.pendingUndo != nil {
            HStack(spacing: 10) {
                Text(model.l("entryDeleted"))
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(palette.primaryInk)
                Button(model.l("undo")) { _ = model.undoDelete() }
                    .buttonStyle(SubtleButton(primary: true, height: 24, accentTint: activeTint))
                    .keyboardShortcut("z", modifiers: .command)
                GhostIconButton(symbol: "xmark", title: model.l("close"), size: 20) {
                    model.dismissUndo()
                }
            }
            .padding(.leading, 14)
            .padding(.trailing, 8)
            .padding(.vertical, 6)
            .background(palette.elevated, in: Capsule(style: .continuous))
            .overlay(Capsule(style: .continuous).strokeBorder(palette.strongBorder, lineWidth: 0.5))
            .shadow(color: .black.opacity(0.16), radius: 12, y: 4)
            .transition(.opacity.combined(with: .move(edge: .bottom)))
        } else if let toast = model.toast {
            Text(toast)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(palette.primaryInk)
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(palette.elevated, in: Capsule(style: .continuous))
                .overlay(Capsule(style: .continuous).strokeBorder(palette.hairline, lineWidth: 0.5))
                .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
                .transition(.opacity)
        }
    }

    private var datePickerPopover: some View {
        VStack(spacing: 12) {
            DatePicker(model.l("jumpToDate"), selection: $jumpDate, displayedComponents: [.date])
                .datePickerStyle(.graphical)
                .labelsHidden()
                .environment(\.locale, model.preferences.language.locale)
            HStack {
                Button(model.l("today")) {
                    jumpDate = model.now
                    model.returnToCurrentWeek()
                    switchToDay(model.today)
                    showDatePicker = false
                }
                .buttonStyle(SubtleButton(height: 26))
                Spacer()
                Button(model.l("jumpToDate")) {
                    let picked = Day(jumpDate)
                    model.jumpTo(date: jumpDate)
                    switchToDay(picked)
                    showDatePicker = false
                }
                .buttonStyle(SubtleButton(primary: true, height: 26))
            }
        }
        .padding(16)
        .frame(width: 276)
    }

    private var keyboardShortcuts: some View {
        Group {
            Button("") { withAnimation(model.reduceMotion ? nil : Tokens.Motion.hover) { showSearch.toggle() } }
                .keyboardShortcut("f", modifiers: .command)
            Button("") { toggleMode() }
                .keyboardShortcut("e", modifiers: .command)
            Button("") { switchToDay(day.adding(days: -1)) }
                .keyboardShortcut("[", modifiers: .command)
            Button("") { if day < model.today { switchToDay(day.adding(days: 1)) } }
                .keyboardShortcut("]", modifiers: .command)
            Button("") { switchToDay(model.today) }
                .keyboardShortcut("t", modifiers: .command)
        }
        .hidden()
    }

    // MARK: - Actions

    private func updateEditingState() {
        model.hasUnsavedEdit = editing != nil && editText != editing?.text
    }

    private func switchToDay(_ target: Day) {
        if target != day {
            guard canLeaveDay() else { return }
        }
        editing = nil
        model.selectDay(target, switchToDayMode: true)
    }

    private func toggleMode() {
        if model.sheetMode == .day && editing != nil {
            guard canLeaveDay() else { return }
            editing = nil
        }
        model.sheetMode = model.sheetMode == .day ? .week : .day
    }

    private func handleEscape() {
        if !handleEscapeHandled() { close() }
    }

    private func handleEscapeHandled() -> Bool {
        if showSearch { showSearch = false; return true }
        if editing != nil { editing = nil; return true }
        return false
    }
}
