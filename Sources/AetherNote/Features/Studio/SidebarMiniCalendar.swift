import SwiftUI
import AetherNoteCore

/// Compact, crisp monthly calendar embedded in the left sidebar for instant date jumping.
struct SidebarMiniCalendar: View {
    @EnvironmentObject var model: AppModel
    var onSelectDay: (Day) -> Void

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    private var palette: Tokens.Palette {
        model.palette(system: scheme, reduceTransparency: reduceTransparency, increasedContrast: contrast == .increased)
    }

    private var weekdayHeaders: [String] {
        let monday = Day(rawValue: "2026-01-05") // known Monday
        return (0..<7).map { offset in
            let s = model.weekday(monday.adding(days: offset))
            return model.preferences.language.resolved == .en ? String(s.prefix(1)) : String(s.suffix(1))
        }
    }

    private var leadingEmptySlots: Int {
        guard let first = model.displayedMonth.monthDays().first, let date = first.date() else { return 0 }
        let weekday = Calendar.journal.component(.weekday, from: date)
        return (weekday + 5) % 7 // Monday = 0
    }

    var body: some View {
        let days = model.displayedMonth.monthDays()
        let leading = leadingEmptySlots

        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                Text(model.monthYearLabel(model.displayedMonth))
                    .font(.system(size: 11.5, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(palette.primaryInk)
                Spacer()
                GhostIconButton(symbol: "chevron.left", title: model.l("prevMonth"), size: 20) {
                    model.shiftDisplayedMonth(-1)
                }
                GhostIconButton(symbol: "chevron.right", title: model.l("nextMonth"), size: 20) {
                    model.shiftDisplayedMonth(1)
                }
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 7), spacing: 4) {
                ForEach(Array(weekdayHeaders.enumerated()), id: \.offset) { _, label in
                    Text(label)
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(palette.tertiaryInk)
                        .frame(maxWidth: .infinity)
                }

                ForEach(0..<leading, id: \.self) { _ in
                    Color.clear.frame(height: 24)
                }

                ForEach(days) { d in
                    dayCell(d)
                }
            }
        }
        .padding(10)
        .insetSurface(radius: Tokens.Radius.md)
    }

    private func dayCell(_ d: Day) -> some View {
        let isSelected = model.section == .day && d == model.activeDay
        let isToday = d == model.today
        let isFuture = d > model.today
        let hasEntries = !model.journal.records(on: d).isEmpty
        let tint = model.journal.mood(on: d)?.color ?? palette.accent

        return Button {
            guard !isFuture else { return }
            onSelectDay(d)
        } label: {
            VStack(spacing: 1.5) {
                Text("\(d.dayOfMonth)")
                    .font(.system(size: 10.5, weight: isSelected || isToday ? .semibold : .regular))
                    .monospacedDigit()
                    .foregroundStyle(
                        isSelected
                            ? Color.white
                            : (isFuture ? palette.tertiaryInk.opacity(0.45) : (isToday ? palette.accent : palette.primaryInk))
                    )
                Circle()
                    .fill(isSelected ? Color.white.opacity(0.9) : (hasEntries ? tint : .clear))
                    .frame(width: 3, height: 3)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 24)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(isSelected ? palette.accent : (isToday ? palette.accent.opacity(0.11) : .clear))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isFuture)
        .accessibilityIdentifier("mini-cal-\(d.rawValue)")
    }
}
