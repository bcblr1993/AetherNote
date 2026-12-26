import SwiftUI
import AetherNoteCore

/// Full Monthly Calendar Explorer, Writing Streaks, Year Activity Heatmap, Mood Breakdown, and "On This Day" Memories.
struct CalendarInsightsView: View {
    @EnvironmentObject var model: AppModel
    var onOpenDay: (Day) -> Void

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    private var palette: Tokens.Palette {
        model.palette(system: scheme, reduceTransparency: reduceTransparency, increasedContrast: contrast == .increased)
    }

    private var weekdayHeaders: [String] {
        let monday = Day(rawValue: "2026-01-05")
        return (0..<7).map { model.weekday(monday.adding(days: $0)) }
    }

    private var leadingEmptySlots: Int {
        guard let first = model.displayedMonth.monthDays().first, let date = first.date() else { return 0 }
        let weekday = Calendar.journal.component(.weekday, from: date)
        return (weekday + 5) % 7
    }

    var body: some View {
        let stats = model.stats
        let memories = model.journal.memories(for: model.today)

        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Header
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(model.l("calendarSection"))
                            .font(.system(size: 26, weight: .bold, design: .rounded))
                            .foregroundStyle(palette.primaryInk)
                        Text(model.monthYearLabel(model.displayedMonth))
                            .font(.system(size: 12.5, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(palette.tertiaryInk)
                    }
                    Spacer()
                    HStack(spacing: 6) {
                        GhostIconButton(symbol: "chevron.left", title: model.l("prevMonth"), size: 26) {
                            model.shiftDisplayedMonth(-1)
                        }
                        Button(model.l("today")) {
                            model.displayedMonth = model.today
                        }
                        .buttonStyle(ActionPillButton(height: 26))
                        GhostIconButton(symbol: "chevron.right", title: model.l("nextMonth"), size: 26) {
                            model.shiftDisplayedMonth(1)
                        }
                        Button { model.exportMonth(model.displayedMonth) } label: {
                            Label(model.l("exportMonth"), systemImage: "square.and.arrow.up").fixedSize()
                        }
                        .buttonStyle(ActionPillButton(height: 26))
                    }
                }
                .padding(.top, 24)

                // 4 Crisp Apple-Health Style Metric Cards
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4), spacing: 12) {
                    statCard(
                        title: model.l("currentStreak"),
                        value: "\(stats.currentStreak)",
                        unit: model.l("daysUnit"),
                        symbol: "flame.fill",
                        tint: Color(red: 0.96, green: 0.55, blue: 0.12)
                    )
                    statCard(
                        title: model.l("longestStreak"),
                        value: "\(stats.longestStreak)",
                        unit: model.l("daysUnit"),
                        symbol: "trophy.fill",
                        tint: Color(red: 0.92, green: 0.70, blue: 0.12)
                    )
                    statCard(
                        title: model.l("totalEntries"),
                        value: "\(stats.totalEntries)",
                        unit: "",
                        symbol: "text.alignleft",
                        tint: palette.accent
                    )
                    statCard(
                        title: model.l("activeDays"),
                        value: "\(stats.activeDays)",
                        unit: model.l("daysUnit"),
                        symbol: "calendar.badge.checkmark",
                        tint: Color(red: 0.06, green: 0.73, blue: 0.51)
                    )
                }

                // Full Monthly Calendar Grid
                monthlyGrid

                // GitHub-style 52-Week Activity Heatmap
                YearHeatmapView(onOpenDay: onOpenDay)

                // Mood Breakdown + On This Day Memories
                if !stats.moodCounts.isEmpty {
                    moodBreakdownCard(counts: stats.moodCounts)
                }

                if !memories.isEmpty {
                    memoriesSection(memories)
                }
            }
            .padding(.horizontal, 36)
            .padding(.bottom, 32)
        }
    }

    private func statCard(title: String, value: String, unit: String, symbol: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(tint)
                Text(title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(palette.secondaryInk)
                    .lineLimit(1)
            }
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value)
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(palette.primaryInk)
                if !unit.isEmpty {
                    Text(unit)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(palette.tertiaryInk)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .insetSurface(radius: Tokens.Radius.lg)
    }

    private var monthlyGrid: some View {
        let days = model.displayedMonth.monthDays()
        let leading = leadingEmptySlots

        return VStack(alignment: .leading, spacing: 10) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
                ForEach(Array(weekdayHeaders.enumerated()), id: \.offset) { _, label in
                    Text(label)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(palette.tertiaryInk)
                        .frame(maxWidth: .infinity)
                        .padding(.bottom, 4)
                }

                ForEach(0..<leading, id: \.self) { _ in
                    Color.clear.frame(height: 56)
                }

                ForEach(days) { d in
                    calendarCell(d)
                }
            }
        }
        .padding(14)
        .insetSurface(radius: Tokens.Radius.lg)
    }

    private func calendarCell(_ d: Day) -> some View {
        let entries = model.journal.records(on: d)
        let mood = model.journal.mood(on: d)
        let isToday = d == model.today
        let isFuture = d > model.today
        let hasStar = entries.contains(where: \.starred)
        let snippet = entries.first?.text
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "**", with: "")
            .replacingOccurrences(of: "`", with: "")

        return Button {
            guard !isFuture else { return }
            onOpenDay(d)
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 4) {
                    Text("\(d.dayOfMonth)")
                        .font(.system(size: 12, weight: isToday || !entries.isEmpty ? .semibold : .regular))
                        .monospacedDigit()
                        .foregroundStyle(isToday ? palette.accent : (isFuture ? palette.tertiaryInk.opacity(0.45) : palette.primaryInk))
                    Spacer(minLength: 0)
                    if hasStar {
                        Image(systemName: "star.fill")
                            .font(.system(size: 8.5))
                            .foregroundStyle(Color(red: 0.96, green: 0.62, blue: 0.04))
                    }
                    if let mood {
                        Circle().fill(mood.color).frame(width: 6, height: 6)
                    } else if !entries.isEmpty {
                        Circle().fill(palette.accent.opacity(0.7)).frame(width: 5, height: 5)
                    }
                }

                if let snippet, !snippet.isEmpty {
                    Text(snippet)
                        .font(.system(size: 10))
                        .foregroundStyle(palette.secondaryInk)
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    Spacer(minLength: 0)
                }
            }
            .padding(7)
            .frame(maxWidth: .infinity, minHeight: 56, maxHeight: 56, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous)
                    .fill(
                        isToday
                            ? palette.accent.opacity(0.11)
                            : (!entries.isEmpty ? palette.elevated : .clear)
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous)
                    .strokeBorder(
                        isToday ? palette.accent.opacity(0.55) : (!entries.isEmpty ? palette.hairline : .clear),
                        lineWidth: isToday ? 1 : 0.5
                    )
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isFuture)
    }

    private func moodBreakdownCard(counts: [DayMood: Int]) -> some View {
        let total = max(1, counts.values.reduce(0, +))
        return VStack(alignment: .leading, spacing: 10) {
            Text(model.l("moodBreakdown"))
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(palette.primaryInk)

            GeometryReader { geo in
                HStack(spacing: 2) {
                    ForEach(DayMood.allCases) { m in
                        let c = counts[m] ?? 0
                        if c > 0 {
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(m.color)
                                .frame(width: max(6, geo.size.width * CGFloat(c) / CGFloat(total) - 2))
                        }
                    }
                }
            }
            .frame(height: 8)

            HStack(spacing: 14) {
                ForEach(DayMood.allCases) { m in
                    let c = counts[m] ?? 0
                    if c > 0 {
                        HStack(spacing: 5) {
                            Circle().fill(m.color).frame(width: 6, height: 6)
                            Text(model.l(m.titleKey))
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(palette.secondaryInk)
                            Text("\(c)")
                                .font(.system(size: 11.5, weight: .semibold))
                                .monospacedDigit()
                                .foregroundStyle(palette.tertiaryInk)
                        }
                    }
                }
                Spacer()
            }
        }
        .padding(16)
        .insetSurface(radius: Tokens.Radius.lg)
    }

    private func memoriesSection(_ memories: [MemoryItem]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(model.l("memoriesTitle"))
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(palette.primaryInk)

            VStack(spacing: 8) {
                ForEach(memories) { item in
                    Button { onOpenDay(item.day) } label: {
                        HStack(alignment: .top, spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(memoryBadge(item))
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(palette.accent)
                                Text(item.day.rawValue)
                                    .font(.system(size: 11))
                                    .monospacedDigit()
                                    .foregroundStyle(palette.tertiaryInk)
                            }
                            .frame(width: 82, alignment: .leading)

                            VStack(alignment: .leading, spacing: 4) {
                                ForEach(item.entries.prefix(2)) { entry in
                                    Text(entry.text.replacingOccurrences(of: "\n", with: " "))
                                        .font(.system(size: 13.5))
                                        .foregroundStyle(palette.primaryInk)
                                        .lineLimit(2)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                            }

                            Image(systemName: "chevron.right")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(palette.tertiaryInk)
                                .padding(.top, 4)
                        }
                        .padding(12)
                        .insetSurface(radius: Tokens.Radius.md)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func memoryBadge(_ item: MemoryItem) -> String {
        switch item.kind {
        case .yearAgo: return "\(item.yearsAgo) \(model.l("yearsAgoUnit"))"
        case .monthAgo: return model.l("monthAgoLabel")
        case .weekAgo: return model.l("weekAgoLabel")
        }
    }
}
