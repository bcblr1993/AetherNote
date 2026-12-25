import SwiftUI
import AetherNoteCore

/// Clean editorial Weekly Digest inside the same Notebook sheet (⌘E).
struct WeekSummarySheet: View {
    @EnvironmentObject var model: AppModel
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
        let total = model.allWeekDays.reduce(0) { $0 + model.journal.records(on: $1).count }
        let recordedDays = model.allWeekDays.filter { !model.journal.records(on: $0).isEmpty }.count

        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(model.l("review"))
                        .font(.system(size: 24, weight: .semibold, design: .rounded))
                        .foregroundStyle(palette.primaryInk)
                    Text("\(model.weekLabel) · \(model.entryCount(total)) · \(recordedDays)/7")
                        .font(.system(size: 12.5, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(palette.tertiaryInk)
                }
                Spacer()
                HStack(spacing: 8) {
                    Button { model.exportWeek() } label: {
                        Label(model.l("export"), systemImage: "square.and.arrow.up").fixedSize()
                    }
                    .buttonStyle(SubtleButton(height: Tokens.Control.sm))
                    Button { model.copy(model.journal.markdown(week: model.week)) } label: {
                        Label(model.l("copyWeek"), systemImage: "doc.on.doc").fixedSize()
                    }
                    .buttonStyle(SubtleButton(primary: true, height: Tokens.Control.sm))
                }
            }
            .padding(.horizontal, 36)
            .padding(.top, 20)
            .padding(.bottom, 16)

            HairlineDivider(inset: 36)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(model.allWeekDays.enumerated()), id: \.element.id) { idx, d in
                        dayDigestRow(d)
                        if idx < model.allWeekDays.count - 1 {
                            HairlineDivider(inset: 0)
                        }
                    }
                }
                .padding(.horizontal, 36)
                .padding(.vertical, 8)
            }
        }
    }

    private func dayDigestRow(_ d: Day) -> some View {
        let entries = model.journal.records(on: d)
        let tint = model.dayColor(d).tint

        return HStack(alignment: .top, spacing: 18) {
            Button { onSelectDay(d) } label: {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Circle().fill(tint).frame(width: 6, height: 6)
                        Text(model.weekday(d))
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(d > model.today ? palette.tertiaryInk : palette.primaryInk)
                    }
                    Text(model.shortDate(d))
                        .font(.system(size: 11, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(palette.tertiaryInk)
                }
                .frame(width: 66, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 7) {
                if entries.isEmpty {
                    Text(model.l(d > model.today ? "future" : "noEntries"))
                        .font(.system(size: 13.5))
                        .foregroundStyle(palette.tertiaryInk)
                } else {
                    ForEach(entries) { entry in
                        Text(entry.text)
                            .font(.system(size: 14.5))
                            .lineSpacing(4)
                            .foregroundStyle(palette.primaryInk)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if model.canEdit(d) {
                GhostIconButton(symbol: "arrow.up.right", title: model.l("edit"), size: 24) {
                    onSelectDay(d)
                }
            }
        }
        .padding(.vertical, 14)
    }
}
