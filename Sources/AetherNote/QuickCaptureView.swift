import SwiftUI
import AetherNoteCore

/// Spotlight-style instant Quick Capture panel (⌃⌥N): type a line, hit Return, done in two seconds.
struct QuickCaptureView: View {
    @EnvironmentObject var model: AppModel
    var close: () -> Void = {}
    var openWorkspace: (Day) -> Void = { _ in }

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    private var day: Day { model.today }
    private var records: [Entry] { model.journal.records(on: day) }
    private var tint: Color { model.dayColor(day).tint }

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

    private var draft: Binding<String> {
        Binding(get: { model.drafts[day.rawValue] ?? "" }, set: { model.setDraft($0, day: day) })
    }

    var body: some View {
        let trimmed = draft.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let nonEmptyLines = draft.wrappedValue
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .count

        VStack(alignment: .leading, spacing: 0) {
            // Compact Header
            HStack(spacing: 10) {
                Circle()
                    .fill(tint)
                    .frame(width: 9, height: 9)
                Text(model.l("today"))
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(palette.primaryInk)
                Text("\(model.weekday(day)) · \(model.shortDate(day))")
                    .font(.system(size: 12, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(palette.secondaryInk)
                Spacer()
                if !records.isEmpty {
                    StatusPill(text: model.entryCount(records.count), accent: true, tint: tint)
                }
                Button { openWorkspace(day) } label: {
                    Label(model.l("openWorkspace"), systemImage: "macwindow").fixedSize()
                }
                .buttonStyle(GlassButton(height: Tokens.Control.sm))
                .keyboardShortcut("o", modifiers: .command)

                IconButton(symbol: "xmark", title: model.l("close"), size: Tokens.Control.sm, action: close)
            }
            .padding(.horizontal, 18)
            .padding(.top, 16)
            .padding(.bottom, 12)

            // Instant Input
            ZStack(alignment: .topLeading) {
                if draft.wrappedValue.isEmpty {
                    Text(model.l("placeholder"))
                        .font(.system(size: 15.5))
                        .foregroundStyle(palette.tertiaryInk)
                        .padding(.horizontal, 15)
                        .padding(.vertical, 10)
                        .allowsHitTesting(false)
                }
                LineInput(
                    text: draft,
                    label: model.l("add"),
                    mode: .compose,
                    fontSize: 15.5,
                    focusToken: model.captureSession,
                    submit: {
                        if model.append(draft.wrappedValue, day: day, splitLines: false) {
                            model.showToast(model.l("captured"))
                        }
                    },
                    cancel: close
                )
                .frame(height: 64)
            }
            .background(palette.inputBackground, in: RoundedRectangle(cornerRadius: Tokens.Radius.md, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Tokens.Radius.md, style: .continuous)
                    .strokeBorder(tint.opacity(0.42), lineWidth: contrast == .increased ? 1.5 : 0.75)
            )
            .padding(.horizontal, 16)

            // Action Bar
            HStack(spacing: 8) {
                if let toast = model.toast {
                    Label(toast, systemImage: "checkmark.circle.fill")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(Color.accentColor)
                } else {
                    Text(model.l("quickCaptureHint"))
                        .font(.system(size: 11))
                        .foregroundStyle(palette.tertiaryInk)
                }
                Spacer(minLength: 8)
                if nonEmptyLines > 1 {
                    Button {
                        if model.append(draft.wrappedValue, day: day, splitLines: true) {
                            model.showToast(model.l("captured"))
                        }
                    } label: {
                        Text("\(model.l("splitAppend")) (\(nonEmptyLines))").fixedSize()
                    }
                    .buttonStyle(GlassButton(height: Tokens.Control.sm))
                }
                Button {
                    if model.append(draft.wrappedValue, day: day, splitLines: false) {
                        model.showToast(model.l("captured"))
                    }
                } label: {
                    Label(model.l("append"), systemImage: "arrow.up").fixedSize()
                }
                .buttonStyle(AccentButton(height: Tokens.Control.sm))
                .disabled(trimmed.isEmpty)
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 14)

            // Today's Latest Entries Preview (up to 3)
            if !records.isEmpty {
                HairlineDivider(inset: 18)
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(records.suffix(3).reversed())) { entry in
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text(model.entryTime(entry.createdAt))
                                .font(.system(size: 11, weight: .medium))
                                .monospacedDigit()
                                .foregroundStyle(palette.tertiaryInk)
                                .frame(width: 44, alignment: .trailing)
                            Text(entry.text.replacingOccurrences(of: "\n", with: " "))
                                .font(.system(size: 13))
                                .foregroundStyle(palette.secondaryInk)
                                .lineLimit(1)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    if records.count > 3 {
                        Button { openWorkspace(day) } label: {
                            Text("\(model.l("viewAllEntries")) (\(records.count))")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(Color.accentColor)
                        }
                        .buttonStyle(.plain)
                        .padding(.leading, 54)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
            }
        }
        .frame(width: 540)
        .windowShell(radius: Tokens.Radius.floating, clear: true, tint: tint)
    }
}
