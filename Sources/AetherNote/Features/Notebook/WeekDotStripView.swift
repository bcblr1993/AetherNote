import SwiftUI
import AetherNoteCore

/// Iconic Tot-inspired 7-day color rail at the top of the notebook and menu bar popover.
struct WeekDotStripView: View {
    @EnvironmentObject var model: AppModel
    var compact: Bool = false
    var onSelectDay: (Day) -> Void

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

    var body: some View {
        HStack(spacing: compact ? 4 : 6) {
            ForEach(Array(model.allWeekDays.enumerated()), id: \.element.id) { index, d in
                dayPill(d, index: index)
            }
        }
    }

    private func dayPill(_ d: Day, index: Int) -> some View {
        let isSelected = model.sheetMode == .day && d == model.activeDay
        let isToday = d == model.today
        let isFuture = d > model.today
        let count = model.journal.records(on: d).count
        let tint = model.dayColor(d).tint

        return Button { onSelectDay(d) } label: {
            VStack(spacing: compact ? 3 : 4) {
                Text(model.weekday(d))
                    .font(.system(size: compact ? 9.5 : 10, weight: isSelected || isToday ? .semibold : .medium))
                    .foregroundStyle(isSelected ? tint : (isFuture ? palette.tertiaryInk : palette.secondaryInk))
                    .lineLimit(1)

                ZStack {
                    if isSelected {
                        Circle()
                            .fill(tint)
                            .frame(width: compact ? 24 : 28, height: compact ? 24 : 28)
                    } else if isToday {
                        Circle()
                            .strokeBorder(tint.opacity(0.8), lineWidth: 1.5)
                            .frame(width: compact ? 24 : 28, height: compact ? 24 : 28)
                    }
                    Text(String(d.rawValue.suffix(2)))
                        .font(.system(size: compact ? 11.5 : 12.5, weight: isSelected || isToday ? .semibold : .medium, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(
                            isSelected
                                ? Color.white
                                : (isFuture ? palette.tertiaryInk : palette.primaryInk)
                        )
                }
                .frame(height: compact ? 24 : 28)

                // Subtle presence dot (filled if entries exist)
                Circle()
                    .fill(count > 0 ? tint : .clear)
                    .frame(width: 4, height: 4)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, compact ? 4 : 6)
            .background(
                RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous)
                    .fill(isSelected ? tint.opacity(effectiveScheme == .dark ? 0.16 : 0.11) : .clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("\(d.rawValue) · \(model.entryCount(count))")
        .accessibilityIdentifier("week-dot-\(d.rawValue)")
    }
}
