import SwiftUI
import AetherNoteCore

/// Flagship Apple-native two-column daily journal studio (Apple Journal × Things 3 × Linear).
struct MainStudioView: View {
    @EnvironmentObject var model: AppModel
    var openSettings: () -> Void = {}
    var canLeaveEdit: () -> Bool = { true }

    @State private var editing: Entry?
    @State private var editText = ""
    @FocusState private var searchFocused: Bool

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    private var effectiveScheme: ColorScheme { model.effectiveColorScheme(system: scheme) }
    private var palette: Tokens.Palette {
        model.palette(system: scheme, reduceTransparency: reduceTransparency, increasedContrast: contrast == .increased)
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            HStack(spacing: 0) {
                sidebar
                    .frame(width: 236)
                    .background {
                        if palette.usesGlass {
                            NativeSidebarGlass().ignoresSafeArea()
                        }
                        palette.sidebar.ignoresSafeArea()
                    }

                Rectangle()
                    .fill(palette.hairline)
                    .frame(width: contrast == .increased ? 1 : 0.5)

                mainContent
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(palette.canvas.ignoresSafeArea())
            }

            feedbackBanner
                .padding(.bottom, 18)
                .allowsHitTesting(model.pendingUndo != nil)

            if let lightbox = model.lightboxPhoto {
                PhotoLightboxView(
                    filename: lightbox.filename,
                    day: lightbox.day,
                    onClose: { model.lightboxPhoto = nil },
                    onOpenDay: { d in navigate { model.openDay(d) } }
                )
                .transition(.opacity)
            }
        }
        .foregroundStyle(palette.primaryInk)
        .environment(\.colorScheme, effectiveScheme)
        .frame(minWidth: 780, minHeight: 540)
        .background { shortcuts }
        .onChange(of: editing?.id) { _, _ in model.hasUnsavedEdit = editing != nil && editText != editing?.text }
        .onChange(of: editText) { _, _ in model.hasUnsavedEdit = editing != nil && editText != editing?.text }
        .onChange(of: model.activeDay) { _, _ in
            editing = nil
            editText = ""
            model.hasUnsavedEdit = false
        }
        .onDisappear { model.hasUnsavedEdit = false }
    }

    // MARK: - Sidebar

    private var sidebar: some View {
        let stats = model.stats
        let todayCount = model.journal.records(on: model.today).count

        return VStack(alignment: .leading, spacing: 0) {
            Spacer().frame(height: 40)

            // Search Field (⌘F)
            HStack(spacing: 7) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(palette.tertiaryInk)
                TextField(model.l("search"), text: $model.searchQuery)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12.5))
                    .focused($searchFocused)
                    .accessibilityIdentifier("studio-search")
                if !model.searchQuery.isEmpty {
                    GhostIconButton(symbol: "xmark.circle.fill", title: model.l("clearSearch"), size: 18) {
                        model.searchQuery = ""
                    }
                }
            }
            .padding(.horizontal, 9)
            .frame(height: 30)
            .background(palette.surface, in: RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous)
                    .strokeBorder(searchFocused ? palette.accent.opacity(0.6) : palette.hairline, lineWidth: searchFocused ? 1 : 0.5)
            )
            .padding(.horizontal, 12)
            .padding(.bottom, 12)

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    // Primary Views
                    VStack(spacing: 2) {
                        navRow(
                            title: model.l("today"),
                            symbol: "sun.max",
                            badge: todayCount > 0 ? "\(todayCount)" : nil,
                            selected: model.searchQuery.isEmpty && model.section == .day && model.activeDay == model.today
                        ) {
                            navigate { model.openToday() }
                        }

                        navRow(
                            title: model.l("timelineSection"),
                            symbol: "clock",
                            badge: stats.activeDays > 0 ? "\(stats.activeDays)" : nil,
                            selected: model.searchQuery.isEmpty && model.section == .timeline
                        ) {
                            navigate { model.section = .timeline }
                        }

                        navRow(
                            title: model.l("calendarSection"),
                            symbol: "calendar",
                            badge: nil,
                            selected: model.searchQuery.isEmpty && model.section == .calendar
                        ) {
                            navigate { model.section = .calendar }
                        }

                        navRow(
                            title: model.l("tasksSection"),
                            symbol: "checklist",
                            badge: stats.openTasks > 0 ? "\(stats.openTasks)" : nil,
                            selected: model.searchQuery.isEmpty && model.section == .tasks
                        ) {
                            navigate { model.section = .tasks }
                        }

                        navRow(
                            title: model.l("starredSection"),
                            symbol: "star",
                            badge: stats.starredCount > 0 ? "\(stats.starredCount)" : nil,
                            selected: model.searchQuery.isEmpty && model.section == .starred
                        ) {
                            navigate { model.section = .starred }
                        }

                        navRow(
                            title: model.l("photosSection"),
                            symbol: "photo.on.rectangle.angled",
                            badge: stats.photoCount > 0 ? "\(stats.photoCount)" : nil,
                            selected: model.searchQuery.isEmpty && model.section == .photos
                        ) {
                            navigate { model.section = .photos }
                        }
                    }
                    .padding(.horizontal, 10)

                    // Compact Mini-Calendar
                    SidebarMiniCalendar { picked in
                        navigate { model.openDay(picked) }
                    }
                    .padding(.horizontal, 12)

                    // Auto-Extracted #Tags
                    if !model.allTags.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(model.l("tagsHeading"))
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(palette.tertiaryInk)
                                .padding(.horizontal, 16)

                            VStack(spacing: 2) {
                                ForEach(model.allTags.prefix(12), id: \.tag) { item in
                                    navRow(
                                        title: item.tag,
                                        symbol: "number",
                                        badge: "\(item.count)",
                                        selected: model.searchQuery.isEmpty && model.section == .tag(item.tag)
                                    ) {
                                        navigate { model.section = .tag(item.tag) }
                                    }
                                }
                            }
                            .padding(.horizontal, 10)
                        }
                    }
                }
                .padding(.bottom, 12)
            }

            HairlineDivider(inset: 12)

            // Footer: Streak Indicator + Settings
            HStack(spacing: 8) {
                if stats.currentStreak > 0 {
                    HStack(spacing: 4) {
                        Image(systemName: "flame.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(Color(red: 0.96, green: 0.55, blue: 0.12))
                        Text("\(stats.currentStreak) \(model.l("daysUnit"))")
                            .font(.system(size: 11.5, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(palette.secondaryInk)
                    }
                } else {
                    Text("AetherNote")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(palette.tertiaryInk)
                }
                Spacer()
                GhostIconButton(symbol: "gearshape", title: model.l("settings"), size: 26, action: openSettings)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
    }

    private func navRow(title: String, symbol: String, badge: String?, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: symbol)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(selected ? palette.accent : palette.secondaryInk)
                    .frame(width: 18)
                Text(title)
                    .font(.system(size: 12.5, weight: selected ? .semibold : .medium))
                    .foregroundStyle(selected ? palette.primaryInk : palette.secondaryInk)
                    .lineLimit(1)
                Spacer(minLength: 4)
                if let badge {
                    Text(badge)
                        .font(.system(size: 10.5, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(selected ? palette.accent : palette.tertiaryInk)
                }
            }
            .padding(.horizontal, 9)
            .frame(height: 30)
            .background(
                RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous)
                    .fill(selected ? palette.accent.opacity(effectiveScheme == .dark ? 0.18 : 0.11) : .clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Main Content Router

    @ViewBuilder
    private var mainContent: some View {
        if !model.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            TimelineFeedView(
                title: model.l("searchResults"),
                editing: $editing,
                editText: $editText,
                onOpenDay: { d in navigate { model.openDay(d) } },
                onSelectTag: { t in navigate { model.searchQuery = ""; model.section = .tag(t) } }
            )
        } else {
            switch model.section {
            case .day:
                DayJournalView(
                    day: model.activeDay,
                    editing: $editing,
                    editText: $editText,
                    onSelectTag: { t in navigate { model.section = .tag(t) } }
                )
            case .timeline:
                TimelineFeedView(
                    title: model.l("timelineSection"),
                    editing: $editing,
                    editText: $editText,
                    onOpenDay: { d in navigate { model.openDay(d) } },
                    onSelectTag: { t in navigate { model.section = .tag(t) } }
                )
            case .calendar:
                CalendarInsightsView { d in
                    navigate { model.openDay(d) }
                }
            case .tasks:
                TasksBoardView(
                    editing: $editing,
                    editText: $editText,
                    onOpenDay: { d in navigate { model.openDay(d) } },
                    onSelectTag: { t in navigate { model.section = .tag(t) } }
                )
            case .starred:
                TimelineFeedView(
                    title: model.l("starredSection"),
                    starredOnly: true,
                    editing: $editing,
                    editText: $editText,
                    onOpenDay: { d in navigate { model.openDay(d) } },
                    onSelectTag: { t in navigate { model.section = .tag(t) } }
                )
            case .photos:
                PhotosGalleryView(
                    onOpenDay: { d in navigate { model.openDay(d) } },
                    onPreviewPhoto: { file, d in model.openLightbox(filename: file, day: d) }
                )
            case .tag(let tagName):
                TimelineFeedView(
                    title: "#\(tagName)",
                    filterTag: tagName,
                    editing: $editing,
                    editText: $editText,
                    onOpenDay: { d in navigate { model.openDay(d) } },
                    onSelectTag: { t in navigate { model.section = .tag(t) } }
                )
            }
        }
    }

    @ViewBuilder
    private var feedbackBanner: some View {
        if model.pendingUndo != nil {
            HStack(spacing: 10) {
                Text(model.l("entryDeleted"))
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(palette.primaryInk)
                Button(model.l("undo")) { _ = model.undoDelete() }
                    .buttonStyle(ActionPillButton(primary: true, height: 24))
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
            .shadow(color: .black.opacity(0.14), radius: 14, y: 4)
        } else if let toast = model.toast {
            Text(toast)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(palette.primaryInk)
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(palette.elevated, in: Capsule(style: .continuous))
                .overlay(Capsule(style: .continuous).strokeBorder(palette.hairline, lineWidth: 0.5))
                .shadow(color: .black.opacity(0.10), radius: 10, y: 4)
        }
    }

    private var shortcuts: some View {
        Group {
            Button("") { searchFocused = true }.keyboardShortcut("f", modifiers: .command)
            Button("") { navigate { model.openToday() } }.keyboardShortcut("t", modifiers: .command)
            Button("") { navigate { model.openDay(model.activeDay.adding(days: -1)) } }.keyboardShortcut("[", modifiers: .command)
            Button("") { if model.activeDay < model.today { navigate { model.openDay(model.activeDay.adding(days: 1)) } } }.keyboardShortcut("]", modifiers: .command)
            Button("") { navigate { model.openToday() } }.keyboardShortcut("1", modifiers: .command)
            Button("") { navigate { model.section = .timeline } }.keyboardShortcut("2", modifiers: .command)
            Button("") { navigate { model.section = .calendar } }.keyboardShortcut("3", modifiers: .command)
            Button("") { navigate { model.section = .tasks } }.keyboardShortcut("4", modifiers: .command)
            Button("") { navigate { model.section = .starred } }.keyboardShortcut("5", modifiers: .command)
            Button("") { navigate { model.section = .photos } }.keyboardShortcut("6", modifiers: .command)
        }
        .hidden()
    }

    private func navigate(_ action: () -> Void) {
        if editing != nil {
            guard canLeaveEdit() else { return }
            editing = nil
        }
        action()
    }
}
