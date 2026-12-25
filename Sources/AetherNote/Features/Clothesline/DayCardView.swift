import SwiftUI
import AetherNoteCore

struct DayCardView: View {
    @EnvironmentObject var model: AppModel
    let day: Day
    let open: () -> Void

    @State private var hovered = false
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    private var records: [Entry] { model.journal.records(on: day) }
    private var tint: Color { model.dayColor(day).tint }
    private var isToday: Bool { day == model.today }
    private var isFuture: Bool { day > model.today }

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
        VStack(spacing: -6) {
            Capsule(style: .continuous)
                .fill(tint)
                .frame(width: 8, height: 22)
                .overlay(Capsule(style: .continuous).strokeBorder(.white.opacity(0.45), lineWidth: 0.75))
                .shadow(color: .black.opacity(0.16), radius: 2, y: 1)
                .zIndex(2)

            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(model.weekday(day))
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(isFuture ? palette.tertiaryInk : palette.primaryInk)
                    if isToday {
                        Circle().fill(tint).frame(width: 5, height: 5)
                    }
                    Spacer(minLength: 0)
                    Text(model.shortDate(day))
                        .font(.system(size: 10.5, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(palette.tertiaryInk)
                }

                if records.isEmpty {
                    Text(model.l(isToday ? "empty" : (isFuture ? "future" : "noEntries")))
                        .font(.system(size: 12))
                        .foregroundStyle(palette.tertiaryInk)
                        .lineLimit(3)
                    Spacer(minLength: 0)
                } else {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(records.prefix(4)) { entry in
                            HStack(alignment: .top, spacing: 5) {
                                Circle().fill(tint).frame(width: 3.5, height: 3.5).padding(.top, 5.5)
                                Text(entry.text.replacingOccurrences(of: "\n", with: " "))
                                    .font(.system(size: 12))
                                    .foregroundStyle(palette.primaryInk)
                                    .lineLimit(2)
                            }
                        }
                    }
                    Spacer(minLength: 0)
                }

                HStack {
                    if isToday {
                        Text(model.l("today"))
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(tint)
                    } else if records.count > 4 {
                        Text("+\(records.count - 4)")
                            .font(.system(size: 10, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(palette.tertiaryInk)
                    }
                    Spacer(minLength: 0)
                    if !records.isEmpty {
                        Text("\(records.count)")
                            .font(.system(size: 10.5, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(palette.secondaryInk)
                    }
                }
            }
            .padding(13)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .noteSurface(radius: Tokens.Radius.xl, tint: tint)
            .overlay(
                RoundedRectangle(cornerRadius: Tokens.Radius.xl, style: .continuous)
                    .strokeBorder(isToday ? tint.opacity(0.85) : .clear, lineWidth: isToday ? 1.25 : 0)
            )
            .shadow(color: .black.opacity(hovered ? 0.20 : 0.10), radius: hovered ? 16 : 8, y: hovered ? 8 : 4)
        }
        .scaleEffect(hovered && !model.reduceMotion ? 1.025 : 1)
        .animation(model.reduceMotion ? nil : Tokens.Motion.quickSpring, value: hovered)
        .contentShape(Rectangle())
        .onTapGesture(perform: open)
        .onHover { hovered = $0 }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(day.rawValue), \(model.weekday(day)), \(model.entryCount(records.count)), \(model.l(isToday ? "today" : (day < model.today ? "editable" : "future")))")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { open() }
        .accessibilityAction(named: Text(model.l("moveLeft"))) { model.move(day, by: -1) }
        .accessibilityAction(named: Text(model.l("moveRight"))) { model.move(day, by: 1) }
        .accessibilityIdentifier("day-\(day.rawValue)")
    }
}
