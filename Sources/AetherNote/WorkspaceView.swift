import SwiftUI
import AppKit
import AetherNoteCore

/// Unified Journal Studio combining week navigation, ⌘F global search, day timeline & inline editor, and Week Digest.
struct WorkspaceView: View {
    @EnvironmentObject var model: AppModel
    var close: () -> Void = {}
    var showLine: (Day) -> Void = { _ in }
    var openSettings: () -> Void = {}
    var canLeaveDay: () -> Bool = { true }

    @State private var searchText = ""
    @FocusState private var searchFocused: Bool
    @State private var showDatePicker = false
    @State private var jumpDate = Date()
    @State private var editing: Entry?
    @State private var editText = ""
    @State private var hoveredEntryID: UUID?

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

    private var day: Day { model.activeDay }
    private var records: [Entry] { model.journal.records(on: day) }
    private var searchQuery: String { searchText.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var searchMatches: [Journal.SearchMatch] { model.journal.search(searchQuery) }
    private var draft: Binding<String> {
        Binding(get: { model.drafts[day.rawValue] ?? "" }, set: { model.setDraft($0, day: day) })
    }

    var body: some View {
        HStack(spacing: 0) {
            sidebar
                .frame(width: 248)
                .background(palette.sidebar)
            Rectangle()
                .fill(palette.hairline)
                .frame(width: contrast == .increased ? 1 : 0.5)
            mainCanvas
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(palette.canvas)
        }
        .windowShell(radius: Tokens.Radius.window)
        .ignoresSafeArea()
        .frame(minWidth: 760, minHeight: 540)
        .onChange(of: editing?.id) { _, _ in updateEditingState() }
        .onChange(of: editText) { _, _ in updateEditingState() }
        .onChange(of: model.activeDay) { _, _ in
            editing = nil
            editText = ""
            model.hasUnsavedEdit = false
        }
        .onDisappear { model.hasUnsavedEdit = false }
        .onKeyPress(.escape) {
            if editing != nil {
                editing = nil
                return .handled
            }
            if !searchText.isEmpty {
                searchText = ""
                return .handled
            }
            return .ignored
        }
    }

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

    private func switchMode(_ mode: WorkspaceMode) {
        if mode != model.workspaceMode && editing != nil {
            guard canLeaveDay() else { return }
            editing = nil
        }
        model.workspaceMode = mode
    }

    // MARK: - Sidebar

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Top breathing room below traffic lights
            Spacer().frame(height: 44)

            // Search Field (⌘F)
            HStack(spacing: 7) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(palette.tertiaryInk)
                TextField(model.l("search"), text: $searchText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12.5))
                    .focused($searchFocused)
                    .accessibilityIdentifier("review-search")
                if !searchText.isEmpty {
                    Button { searchText = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(palette.tertiaryInk)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(model.l("clearSearch"))
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 32)
            .background(palette.inputBackground, in: RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous)
                    .strokeBorder(searchFocused ? Color.accentColor.opacity(0.6) : palette.hairline, lineWidth: searchFocused ? 1 : 0.5)
            )
            .padding(.horizontal, 14)
            .padding(.bottom, 12)
            .background { Button("") { searchFocused = true }.keyboardShortcut("f", modifiers: .command).hidden() }

            if searchQuery.isEmpty {
                // Mode Switcher (Day vs Week Digest)
                HStack(spacing: 4) {
                    modeSegment(title: model.l("dayTab"), symbol: "text.alignleft", mode: .day, shortcut: "1")
                    modeSegment(title: model.l("weekTab"), symbol: "rectangle.stack", mode: .week, shortcut: "2")
                }
                .padding(3)
                .background(palette.inputBackground, in: RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous))
                .padding(.horizontal, 14)
                .padding(.bottom, 14)

                // Week Navigation Header
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        Button { model.navigateWeek(-1) } label: {
                            Image(systemName: "chevron.left").font(.system(size: 11, weight: .semibold)).frame(width: 24, height: 24)
                        }
                        .buttonStyle(GlassButton(compact: true, height: 24))
                        .help(model.l("previous"))
                        .accessibilityLabel(model.l("previous"))

                        Button {
                            jumpDate = model.week.date() ?? model.now
                            showDatePicker.toggle()
                        } label: {
                            Text(model.weekLabel)
                                .font(.system(size: 11.5, weight: .semibold))
                                .monospacedDigit()
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(palette.primaryInk)
                        .help(model.l("jumpToDate"))
                        .popover(isPresented: $showDatePicker, arrowEdge: .trailing) {
                            datePickerPopover
                        }

                        Button { model.navigateWeek(1) } label: {
                            Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).frame(width: 24, height: 24)
                        }
                        .buttonStyle(GlassButton(compact: true, height: 24))
                        .help(model.l("next"))
                        .accessibilityLabel(model.l("next"))
                    }

                    HStack(spacing: 6) {
                        CurrentWeekButton(compact: true)
                        Spacer(minLength: 0)
                        let weekCount = model.allWeekDays.reduce(0) { $0 + model.journal.records(on: $1).count }
                        Text(model.entryCount(weekCount))
                            .font(.system(size: 11, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(palette.tertiaryInk)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 10)

                // 7-Day Interactive List
                ScrollView {
                    VStack(spacing: 3) {
                        ForEach(model.allWeekDays) { d in
                            sidebarDayRow(d)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                }
            } else {
                // Live Search Results in Sidebar
                HStack {
                    Text(model.l("searchResults"))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(palette.secondaryInk)
                    Spacer()
                    let matchedCount = searchMatches.reduce(0) { $0 + $1.entries.count }
                    Text(model.entryCount(matchedCount))
                        .font(.system(size: 11, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(palette.tertiaryInk)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 8)

                if searchMatches.isEmpty {
                    VStack(spacing: 10) {
                        Spacer()
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 22, weight: .light))
                            .foregroundStyle(palette.tertiaryInk)
                        Text(model.l("noSearchResults"))
                            .font(.system(size: 12.5))
                            .foregroundStyle(palette.secondaryInk)
                            .multilineTextAlignment(.center)
                        Spacer()
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.horizontal, 16)
                } else {
                    ScrollView {
                        VStack(spacing: 4) {
                            ForEach(searchMatches) { match in
                                searchResultRow(match)
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.bottom, 8)
                    }
                }
            }

            Spacer(minLength: 0)
            HairlineDivider(inset: 14)

            // Bottom Utility Bar
            HStack(spacing: 8) {
                if model.preferences.lineEnabled {
                    Button { showLine(day) } label: {
                        Label(model.l("clotheslineShort"), systemImage: "line.3.horizontal.decrease")
                            .font(.system(size: 11.5, weight: .medium))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    .buttonStyle(GlassButton(height: Tokens.Control.sm))
                    .accessibilityIdentifier("review-show-line")
                    .help(model.l("show"))
                }
                Spacer(minLength: 4)
                IconButton(symbol: "slider.horizontal.3", title: model.l("settings"), size: Tokens.Control.sm, action: openSettings)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
    }

    private func modeSegment(title: String, symbol: String, mode: WorkspaceMode, shortcut: KeyEquivalent) -> some View {
        let active = model.workspaceMode == mode
        return Button { switchMode(mode) } label: {
            HStack(spacing: 5) {
                Image(systemName: symbol).font(.system(size: 11, weight: .semibold))
                Text(title).font(.system(size: 11.5, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.82)
            }
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity)
            .frame(height: 26)
            .foregroundStyle(active ? palette.primaryInk : palette.secondaryInk)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(active ? palette.elevated : .clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(active ? palette.hairline : .clear, lineWidth: 0.5)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .keyboardShortcut(shortcut, modifiers: .command)
    }

    private func sidebarDayRow(_ d: Day) -> some View {
        let isSelected = model.workspaceMode == .day && d == day
        let isToday = d == model.today
        let isFuture = d > model.today
        let dayEntries = model.journal.records(on: d)
        let color = model.dayColor(d).tint
        let preview = dayEntries.last?.text.replacingOccurrences(of: "\n", with: " ")

        return Button { switchToDay(d) } label: {
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(dayEntries.isEmpty && !isToday ? color.opacity(0.35) : color)
                    .frame(width: 3.5, height: 28)

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Text(model.weekday(d))
                            .font(.system(size: 12.5, weight: isSelected || isToday ? .semibold : .medium))
                            .foregroundStyle(isFuture ? palette.tertiaryInk : palette.primaryInk)
                        Text(String(d.rawValue.suffix(2)))
                            .font(.system(size: 11.5, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(palette.secondaryInk)
                        if isToday {
                            Circle()
                                .fill(Color.accentColor)
                                .frame(width: 5, height: 5)
                        }
                        Spacer(minLength: 0)
                        if !dayEntries.isEmpty {
                            Text("\(dayEntries.count)")
                                .font(.system(size: 10.5, weight: .semibold))
                                .monospacedDigit()
                                .foregroundStyle(isSelected ? palette.primaryInk : palette.tertiaryInk)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1.5)
                                .background(palette.surface, in: Capsule(style: .continuous))
                        }
                    }

                    Text(preview ?? (isFuture ? model.l("future") : (isToday ? model.l("empty") : "—")))
                        .font(.system(size: 11))
                        .foregroundStyle(preview != nil ? palette.secondaryInk : palette.tertiaryInk)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous)
                    .fill(isSelected ? color.opacity(effectiveScheme == .dark ? 0.22 : 0.16) : .clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous)
                    .strokeBorder(isSelected ? color.opacity(0.42) : .clear, lineWidth: 0.75)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("sidebar-day-\(d.rawValue)")
    }

    private func searchResultRow(_ match: Journal.SearchMatch) -> some View {
        let isSelected = model.workspaceMode == .day && match.day == day
        let color = model.dayColor(match.day).tint
        return Button { switchToDay(match.day) } label: {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Circle().fill(color).frame(width: 6, height: 6)
                    Text(match.day.rawValue)
                        .font(.system(size: 11, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(palette.primaryInk)
                    Text(model.weekday(match.day))
                        .font(.system(size: 11))
                        .foregroundStyle(palette.secondaryInk)
                    Spacer()
                    Text("\(match.entries.count)")
                        .font(.system(size: 10.5, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(palette.tertiaryInk)
                }
                if let first = match.entries.first {
                    Text(first.text.replacingOccurrences(of: "\n", with: " "))
                        .font(.system(size: 11.5))
                        .foregroundStyle(palette.secondaryInk)
                        .lineLimit(2)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous)
                    .fill(isSelected ? color.opacity(effectiveScheme == .dark ? 0.22 : 0.15) : palette.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous)
                    .strokeBorder(isSelected ? color.opacity(0.45) : palette.hairline, lineWidth: 0.5)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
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
                .buttonStyle(GlassButton(height: Tokens.Control.sm))
                Spacer()
                Button(model.l("jumpToDate")) {
                    let picked = Day(jumpDate)
                    model.jumpTo(date: jumpDate)
                    switchToDay(picked)
                    showDatePicker = false
                }
                .buttonStyle(AccentButton(height: Tokens.Control.sm))
            }
        }
        .padding(16)
        .frame(width: 280)
    }

    // MARK: - Main Canvas

    @ViewBuilder
    private var mainCanvas: some View {
        if model.workspaceMode == .day {
            dayDetailCanvas
        } else {
            weekDigestCanvas
        }
    }

    // MARK: - Day Detail Canvas

    private var dayDetailCanvas: some View {
        let tint = model.dayColor(day).tint
        return VStack(spacing: 0) {
            // Top Toolbar & Date Header
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 8) {
                    GlassGroup(spacing: 6) {
                        HStack(spacing: 6) {
                            Button { switchToDay(day.adding(days: -1)) } label: {
                                Image(systemName: "chevron.left").font(.system(size: 12, weight: .semibold)).frame(width: 28, height: 28)
                            }
                            .buttonStyle(GlassButton(compact: true, height: Tokens.Control.sm))
                            .help(model.l("prevDay"))
                            .accessibilityLabel(model.l("prevDay"))
                            .keyboardShortcut("[", modifiers: .command)

                            Button { switchToDay(day.adding(days: 1)) } label: {
                                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).frame(width: 28, height: 28)
                            }
                            .buttonStyle(GlassButton(compact: true, height: Tokens.Control.sm))
                            .disabled(day >= model.today)
                            .help(model.l("nextDay"))
                            .accessibilityLabel(model.l("nextDay"))
                            .keyboardShortcut("]", modifiers: .command)

                            if day != model.today {
                                Button(model.l("today")) { switchToDay(model.today) }
                                    .buttonStyle(GlassButton(height: Tokens.Control.sm))
                            }
                        }
                    }

                    Spacer()

                    GlassGroup(spacing: 6) {
                        HStack(spacing: 6) {
                            DayColorButton(day: day, compactHeight: true)
                            IconButton(symbol: "doc.on.doc", title: model.l("copy"), size: Tokens.Control.sm) {
                                model.copy(records.map(\.text).joined(separator: "\n"))
                            }
                            .disabled(records.isEmpty)

                            if model.preferences.lineEnabled {
                                Button { showLine(day) } label: {
                                    Label(model.l("backToWeek"), systemImage: "line.3.horizontal.decrease").fixedSize()
                                }
                                .buttonStyle(GlassButton(height: Tokens.Control.sm))
                                .accessibilityIdentifier("back-to-week")
                            }
                        }
                    }
                }
                .padding(.top, 20)

                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(tint)
                        .frame(width: 4, height: 24)
                        .alignmentGuide(.firstTextBaseline) { d in d[.bottom] - 3 }

                    Text(model.fullWeekday(day))
                        .font(.system(size: 24, weight: .semibold, design: .rounded))
                        .foregroundStyle(palette.primaryInk)

                    Text(day.rawValue)
                        .font(.system(size: 13.5, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(palette.secondaryInk)

                    StatusPill(
                        text: model.l(day == model.today ? "today" : (day < model.today ? "editable" : "future")),
                        accent: day == model.today,
                        tint: day == model.today ? tint : nil
                    )

                    Spacer()

                    if !records.isEmpty {
                        Text(model.entryCount(records.count))
                            .font(.system(size: 12, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(palette.tertiaryInk)
                    }
                }
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 16)

            HairlineDivider(inset: 28)

            // Entry Timeline (Single-Layer Clean Reading Canvas)
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        if records.isEmpty {
                            emptyDayState(tint: tint)
                        } else {
                            ForEach(Array(records.enumerated()), id: \.element.id) { idx, entry in
                                entryRow(entry, tint: tint)
                                if idx < records.count - 1 {
                                    HairlineDivider(inset: 0)
                                }
                            }
                        }
                        Color.clear.frame(height: 12).id("bottom")
                    }
                    .padding(.horizontal, 28)
                    .padding(.top, 8)
                }
                .onChange(of: records.count) { _, _ in
                    withAnimation(model.reduceMotion ? nil : .easeOut(duration: 0.2)) {
                        proxy.scrollTo("bottom", anchor: .bottom)
                    }
                }
            }

            // Floating Undo / Toast Banner
            if model.pendingUndo != nil {
                HStack(spacing: 12) {
                    Image(systemName: "trash").font(.system(size: 12)).foregroundStyle(palette.secondaryInk)
                    Text(model.l("entryDeleted"))
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(palette.primaryInk)
                    Spacer()
                    Button(model.l("undo")) { _ = model.undoDelete() }
                        .buttonStyle(AccentButton(height: Tokens.Control.sm))
                        .keyboardShortcut("z", modifiers: .command)
                    Button { model.dismissUndo() } label: {
                        Image(systemName: "xmark").font(.system(size: 11, weight: .semibold))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(palette.tertiaryInk)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(palette.elevated, in: RoundedRectangle(cornerRadius: Tokens.Radius.md, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: Tokens.Radius.md, style: .continuous).strokeBorder(palette.hairline, lineWidth: 0.5))
                .padding(.horizontal, 28)
                .padding(.bottom, 8)
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            } else if let toast = model.toast {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 12)).foregroundStyle(Color.accentColor)
                    Text(toast).font(.system(size: 12, weight: .medium)).foregroundStyle(palette.primaryInk)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(palette.elevated, in: Capsule(style: .continuous))
                .overlay(Capsule(style: .continuous).strokeBorder(palette.hairline, lineWidth: 0.5))
                .padding(.bottom, 8)
                .transition(.opacity)
            }

            // Always-Ready Composer Dock
            if editing == nil && (model.canEdit(day) || !draft.wrappedValue.isEmpty) {
                composerDock(tint: tint)
                    .padding(.horizontal, 24)
                    .padding(.top, 8)
                    .padding(.bottom, 20)
            }
        }
    }

    private func emptyDayState(tint: Color) -> some View {
        VStack(spacing: 10) {
            Image(systemName: day > model.today ? "calendar.badge.clock" : "sparkles")
                .font(.system(size: 26, weight: .light))
                .foregroundStyle(tint.opacity(0.85))
            Text(model.l(day == model.today ? "empty" : (day > model.today ? "futureHint" : "noEntries")))
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(palette.secondaryInk)
            if day < model.today {
                Text(model.l("historyHint"))
                    .font(.system(size: 12))
                    .foregroundStyle(palette.tertiaryInk)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 56)
    }

    private func entryRow(_ entry: Entry, tint: Color) -> some View {
        let isEditing = editing?.id == entry.id
        let isHovered = hoveredEntryID == entry.id

        return VStack(alignment: .leading, spacing: 8) {
            if isEditing {
                VStack(alignment: .leading, spacing: 10) {
                    LineInput(
                        text: $editText,
                        label: model.l("edit"),
                        mode: .edit,
                        fontSize: 14.5,
                        focusToken: model.editorSession + entry.id.hashValue,
                        submit: { saveEdit(entry) },
                        cancel: { editing = nil }
                    )
                    .frame(height: 96)
                    .background(palette.inputBackground, in: RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous)
                            .strokeBorder(tint.opacity(0.65), lineWidth: 1)
                    )

                    HStack(spacing: 8) {
                        Text(model.l("editHint"))
                            .font(.system(size: 11))
                            .foregroundStyle(palette.tertiaryInk)
                        Spacer()
                        Button(model.l("cancel")) { editing = nil }
                            .buttonStyle(GlassButton(height: Tokens.Control.sm))
                        Button(model.l("save")) { saveEdit(entry) }
                            .buttonStyle(AccentButton(height: Tokens.Control.sm))
                            .disabled(editText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
                .padding(.vertical, 12)
            } else {
                HStack(alignment: .top, spacing: 14) {
                    VStack(alignment: .trailing, spacing: 3) {
                        Text(model.entryTime(entry.createdAt))
                            .font(.system(size: 11.5, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(palette.tertiaryInk)
                        if entry.modifiedAt > entry.createdAt.addingTimeInterval(60) {
                            Text(model.l("edited"))
                                .font(.system(size: 9.5, weight: .medium))
                                .foregroundStyle(palette.tertiaryInk.opacity(0.8))
                        }
                    }
                    .frame(width: 54, alignment: .trailing)
                    .padding(.top, 2)

                    Circle()
                        .fill(tint)
                        .frame(width: 6, height: 6)
                        .padding(.top, 7)

                    Text(entry.text)
                        .font(.system(size: 14.5))
                        .lineSpacing(5)
                        .foregroundStyle(palette.primaryInk)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    if model.canEdit(day) && editing == nil {
                        HStack(spacing: 2) {
                            inlineActionButton("pencil", help: model.l("edit")) {
                                editing = entry
                                editText = entry.text
                            }
                            inlineActionButton("doc.on.doc", help: model.l("copy")) {
                                model.copy(entry.text)
                            }
                            inlineActionButton("trash", help: model.l("delete"), destructive: true) {
                                model.remove(entry, day: day, allowUndo: true)
                            }
                        }
                        .opacity(isHovered ? 1 : 0.001)
                        .animation(model.reduceMotion ? nil : Tokens.Motion.hover, value: isHovered)
                    }
                }
                .padding(.vertical, 13)
                .contentShape(Rectangle())
                .onHover { hovering in
                    hoveredEntryID = hovering ? entry.id : (hoveredEntryID == entry.id ? nil : hoveredEntryID)
                }
                .onTapGesture(count: 2) {
                    guard model.canEdit(day), editing == nil else { return }
                    editing = entry
                    editText = entry.text
                }
            }
        }
    }

    private func inlineActionButton(_ symbol: String, help: String, destructive: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(destructive ? Color.red.opacity(0.85) : palette.secondaryInk)
                .frame(width: 26, height: 26)
                .background(palette.surface, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
        }
        .buttonStyle(.plain)
        .help(help)
        .accessibilityLabel(help)
    }

    private func saveEdit(_ entry: Entry) {
        if model.edit(entry, text: editText, day: day) {
            editing = nil
        }
    }

    private func composerDock(tint: Color) -> some View {
        let trimmed = draft.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let nonEmptyLines = draft.wrappedValue
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .count

        return VStack(alignment: .leading, spacing: 8) {
            if model.canEdit(day) {
                ZStack(alignment: .topLeading) {
                    if draft.wrappedValue.isEmpty {
                        Text(model.l("placeholder"))
                            .font(.system(size: 14.5))
                            .foregroundStyle(palette.tertiaryInk)
                            .padding(.horizontal, 15)
                            .padding(.vertical, 10)
                            .allowsHitTesting(false)
                    }
                    LineInput(
                        text: draft,
                        label: model.l("add"),
                        mode: .compose,
                        fontSize: 14.5,
                        focusToken: model.editorSession,
                        submit: { _ = model.append(draft.wrappedValue, day: day, splitLines: false) },
                        cancel: close
                    )
                    .frame(height: 60)
                }

                HStack(spacing: 8) {
                    Text(model.l("inputHint"))
                        .font(.system(size: 11))
                        .foregroundStyle(palette.tertiaryInk)
                    if draft.wrappedValue.count >= 3_500 {
                        StatusPill(text: "\(draft.wrappedValue.count) / 4000", accent: draft.wrappedValue.count > 4_000)
                    }
                    Spacer(minLength: 8)
                    if nonEmptyLines > 1 {
                        Button { _ = model.append(draft.wrappedValue, day: day, splitLines: true) } label: {
                            Text("\(model.l("splitAppend")) (\(nonEmptyLines))").fixedSize()
                        }
                        .buttonStyle(GlassButton(height: Tokens.Control.sm))
                        .accessibilityIdentifier("split-append")
                    }
                    Button { _ = model.append(draft.wrappedValue, day: day, splitLines: false) } label: {
                        Label(model.l("append"), systemImage: "arrow.up").fixedSize()
                    }
                    .buttonStyle(AccentButton(height: Tokens.Control.sm))
                    .disabled(trimmed.isEmpty)
                }
                .padding(.horizontal, 6)
            } else if !draft.wrappedValue.isEmpty {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(model.l("draft")).font(.system(size: 11.5, weight: .semibold)).foregroundStyle(palette.secondaryInk)
                        Text(draft.wrappedValue).font(.system(size: 12.5)).foregroundStyle(palette.primaryInk).lineLimit(3)
                    }
                    Spacer()
                    Button(model.l("draftToday")) { model.bringDraftToToday(from: day) }
                        .buttonStyle(AccentButton(height: Tokens.Control.sm))
                }
                .padding(6)
            }
        }
        .padding(10)
        .background(palette.inputBackground, in: RoundedRectangle(cornerRadius: Tokens.Radius.lg, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Tokens.Radius.lg, style: .continuous)
                .strokeBorder(model.canEdit(day) ? tint.opacity(0.38) : palette.hairline, lineWidth: contrast == .increased ? 1.5 : 0.75)
        )
    }

    // MARK: - Week Digest Canvas

    private var weekDigestCanvas: some View {
        let total = model.allWeekDays.reduce(0) { $0 + model.journal.records(on: $1).count }
        let recordedDays = model.allWeekDays.filter { !model.journal.records(on: $0).isEmpty }.count

        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(model.l("review"))
                        .font(.system(size: 24, weight: .semibold, design: .rounded))
                        .foregroundStyle(palette.primaryInk)
                    Text(model.weekLabel)
                        .font(.system(size: 13, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(palette.secondaryInk)
                }
                Spacer()
                StatusPill(text: model.entryCount(total), accent: true)
                StatusPill(text: "\(model.l("recordedDays")) · \(recordedDays) / 7")
            }
            .padding(.horizontal, 28)
            .padding(.top, 26)
            .padding(.bottom, 16)

            HairlineDivider(inset: 28)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(model.allWeekDays.enumerated()), id: \.element.id) { idx, d in
                        weekDigestRow(d, entries: model.journal.records(on: d))
                        if idx < model.allWeekDays.count - 1 {
                            HairlineDivider(inset: 0)
                        }
                    }
                }
                .padding(.horizontal, 28)
                .padding(.vertical, 8)
            }

            HairlineDivider(inset: 28)

            HStack(spacing: 10) {
                if let toast = model.toast {
                    Label(toast, systemImage: "checkmark.circle.fill")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Color.accentColor)
                }
                Spacer()
                Button { model.exportWeek() } label: {
                    Label(model.l("export"), systemImage: "square.and.arrow.up").fixedSize()
                }
                .buttonStyle(GlassButton(height: Tokens.Control.md))
                Button { model.copy(model.journal.markdown(week: model.week)) } label: {
                    Label(model.l("copyWeek"), systemImage: "doc.on.doc").fixedSize()
                }
                .buttonStyle(AccentButton(height: Tokens.Control.md))
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 16)
        }
    }

    private func weekDigestRow(_ d: Day, entries: [Entry]) -> some View {
        let color = model.dayColor(d).tint
        return HStack(alignment: .top, spacing: 16) {
            VStack(spacing: 2) {
                Text(String(d.rawValue.suffix(2)))
                    .font(.system(size: 20, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(d > model.today ? palette.tertiaryInk : palette.primaryInk)
                Text(model.weekday(d))
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(palette.secondaryInk)
            }
            .frame(width: 44)
            .padding(.vertical, 6)
            .background(color.opacity(effectiveScheme == .dark ? 0.18 : 0.14), in: RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous))

            VStack(alignment: .leading, spacing: 8) {
                if entries.isEmpty {
                    Text(model.l(d > model.today ? "future" : "noEntries"))
                        .font(.system(size: 13))
                        .foregroundStyle(palette.tertiaryInk)
                        .padding(.vertical, 10)
                } else {
                    ForEach(entries) { entry in
                        HStack(alignment: .top, spacing: 8) {
                            Circle().fill(color).frame(width: 4.5, height: 4.5).padding(.top, 7)
                            Text(entry.text)
                                .font(.system(size: 14))
                                .lineSpacing(4)
                                .foregroundStyle(palette.primaryInk)
                                .textSelection(.enabled)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if model.canEdit(d) {
                IconButton(symbol: "arrow.up.right", title: model.l("edit"), size: Tokens.Control.sm) {
                    switchToDay(d)
                }
            }
        }
        .padding(.vertical, 14)
    }
}
