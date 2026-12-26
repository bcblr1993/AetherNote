import SwiftUI
import AetherNoteCore

/// GitHub-style 52-week × 7-day activity heatmap with hover tooltips and click-to-open-day.
struct YearHeatmapView: View {
    @EnvironmentObject var model: AppModel
    var onOpenDay: (Day) -> Void

    @State private var hoveredDay: Day?

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    private var effectiveScheme: ColorScheme { model.effectiveColorScheme(system: scheme) }
    private var palette: Tokens.Palette {
        model.palette(system: scheme, reduceTransparency: reduceTransparency, increasedContrast: contrast == .increased)
    }

    private var weeks: [[Day]] {
        let currentWeek = model.today.week()
        guard let thisMonday = currentWeek.first else { return [] }
        return (0..<52).reversed().map { weeksAgo in
            let monday = thisMonday.adding(days: -7 * weeksAgo)
            return (0..<7).map { monday.adding(days: $0) }
        }
    }

    var body: some View {
        let grid = weeks

        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(model.l("yearHeatmap"))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(palette.primaryInk)
                Spacer()
                if let hoveredDay {
                    let c = model.journal.records(on: hoveredDay).count
                    Text("\(hoveredDay.rawValue) · \(model.entryCount(c))")
                        .font(.system(size: 11, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(palette.secondaryInk)
                } else {
                    legend
                }
            }

            GeometryReader { geo in
                let cols = max(grid.count, 1)
                let spacing: CGFloat = 2
                let cell = max(6, min(11, floor((geo.size.width - CGFloat(cols - 1) * spacing) / CGFloat(cols))))
                HStack(spacing: spacing) {
                    ForEach(Array(grid.enumerated()), id: \.offset) { _, week in
                        VStack(spacing: spacing) {
                            ForEach(week) { d in
                                heatCell(d, size: cell)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .frame(height: 82)
        }
        .padding(16)
        .insetSurface(radius: Tokens.Radius.lg)
    }

    private func heatCell(_ d: Day, size: CGFloat) -> some View {
        let isFuture = d > model.today
        let count = isFuture ? 0 : model.journal.records(on: d).count
        let isHovered = hoveredDay == d

        return Button {
            guard !isFuture else { return }
            onOpenDay(d)
        } label: {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(cellColor(count: count, isFuture: isFuture))
                .frame(width: size, height: size)
                .overlay(
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .strokeBorder(isHovered ? palette.primaryInk.opacity(0.65) : .clear, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .disabled(isFuture)
        .onHover { hovering in
            hoveredDay = hovering ? d : (hoveredDay == d ? nil : hoveredDay)
        }
        .help("\(d.rawValue) · \(model.entryCount(count))")
    }

    private func cellColor(count: Int, isFuture: Bool) -> Color {
        if isFuture {
            return effectiveScheme == .dark ? Color.white.opacity(0.02) : Color.black.opacity(0.025)
        }
        switch count {
        case 0:
            return effectiveScheme == .dark ? Color.white.opacity(0.06) : Color.black.opacity(0.055)
        case 1:
            return palette.accent.opacity(effectiveScheme == .dark ? 0.35 : 0.28)
        case 2:
            return palette.accent.opacity(effectiveScheme == .dark ? 0.56 : 0.48)
        case 3...4:
            return palette.accent.opacity(effectiveScheme == .dark ? 0.78 : 0.72)
        default:
            return palette.accent
        }
    }

    private var legend: some View {
        HStack(spacing: 4) {
            Text(model.l("lessLabel"))
                .font(.system(size: 10))
                .foregroundStyle(palette.tertiaryInk)
            ForEach([0, 1, 2, 3, 5], id: \.self) { level in
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(cellColor(count: level, isFuture: false))
                    .frame(width: 9, height: 9)
            }
            Text(model.l("moreLabel"))
                .font(.system(size: 10))
                .foregroundStyle(palette.tertiaryInk)
        }
    }
}
