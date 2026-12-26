import SwiftUI
import AetherNoteCore

/// Lightweight Menu Bar Quick Capture Popover (⌃⌥N or left-click menu bar icon): always-visible composer + today's stream.
struct QuickCapturePopoverView: View {
    @EnvironmentObject var model: AppModel
    var close: () -> Void = {}
    var openStudio: (Day) -> Void = { _ in }
    var openSettings: () -> Void = {}

    @State private var editing: Entry?
    @State private var editText = ""
    @State private var composeAsTask = false

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    private var effectiveScheme: ColorScheme { model.effectiveColorScheme(system: scheme) }
    private var palette: Tokens.Palette {
        model.palette(system: scheme, reduceTransparency: reduceTransparency, increasedContrast: contrast == .increased)
    }

    private var day: Day { model.today }
    private var records: [Entry] { model.journal.records(on: day) }
    private var draft: Binding<String> {
        Binding(get: { model.drafts[day.rawValue] ?? "" }, set: { model.setDraft($0, day: day) })
    }

    var body: some View {
        let trimmed = draft.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines)

        VStack(spacing: 0) {
            // Compact Today Header
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(model.editorialDate(day))
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(palette.primaryInk)
                Text(model.weekday(day))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(palette.tertiaryInk)
                Spacer()
                if !records.isEmpty {
                    Text(model.entryCount(records.count))
                        .font(.system(size: 11, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(palette.tertiaryInk)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 10)

            // Always-Visible Quick Composer at Top!
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .top, spacing: 8) {
                    Button { composeAsTask.toggle() } label: {
                        Image(systemName: composeAsTask ? "circle" : "plus")
                            .font(.system(size: composeAsTask ? 14 : 11, weight: .semibold))
                            .foregroundStyle(composeAsTask || !trimmed.isEmpty ? palette.accent : palette.tertiaryInk)
                            .frame(width: 18, height: 24)
                    }
                    .buttonStyle(.plain)
                    .help(model.l("toggleTask"))

                    ZStack(alignment: .topLeading) {
                        if draft.wrappedValue.isEmpty {
                            Text(model.l(composeAsTask ? "taskPlaceholder" : "placeholder"))
                                .font(.system(size: 13.5))
                                .foregroundStyle(palette.tertiaryInk)
                                .padding(.top, 4)
                                .allowsHitTesting(false)
                        }
                        LineInput(
                            text: draft,
                            label: model.l("add"),
                            mode: .compose,
                            fontSize: 13.5,
                            inset: NSSize(width: 0, height: 4),
                            focusToken: model.focusToken,
                            submit: submitDraft,
                            cancel: close
                        )
                        .frame(height: 52)
                    }
                }

                if !trimmed.isEmpty {
                    HStack {
                        Spacer()
                        Button(action: submitDraft) {
                            Label(model.l("saveLine"), systemImage: "return").fixedSize()
                        }
                        .buttonStyle(ActionPillButton(primary: true, height: 24))
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .insetSurface(radius: Tokens.Radius.md)
            .padding(.horizontal, 14)
            .padding(.bottom, 10)

            HairlineDivider(inset: 14)

            // Today's Stream (newest first for quick scanning)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    if records.isEmpty {
                        Text(model.l("empty"))
                            .font(.system(size: 13))
                            .foregroundStyle(palette.tertiaryInk)
                            .padding(.vertical, 28)
                            .frame(maxWidth: .infinity)
                    } else {
                        let ordered = Array(records.reversed())
                        ForEach(Array(ordered.enumerated()), id: \.element.id) { idx, entry in
                            EntryRowView(
                                entry: entry,
                                day: day,
                                compact: true,
                                editing: $editing,
                                editText: $editText,
                                onTapTag: { tag in
                                    model.section = .tag(tag)
                                    openStudio(day)
                                }
                            )
                            if idx < ordered.count - 1 {
                                HairlineDivider()
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
            }

            if model.pendingUndo != nil {
                HStack(spacing: 8) {
                    Text(model.l("entryDeleted"))
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(palette.primaryInk)
                    Spacer()
                    Button(model.l("undo")) { _ = model.undoDelete() }
                        .buttonStyle(ActionPillButton(primary: true, height: 22))
                        .keyboardShortcut("z", modifiers: .command)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(palette.surface)
            }

            HairlineDivider()

            HStack(spacing: 8) {
                if let mood = model.journal.mood(on: day) {
                    HStack(spacing: 4) {
                        Image(systemName: mood.symbol).font(.system(size: 10.5)).foregroundStyle(mood.color)
                        Text(model.l(mood.titleKey)).font(.system(size: 11, weight: .medium)).foregroundStyle(palette.secondaryInk)
                    }
                } else {
                    Text("AetherNote")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(palette.tertiaryInk)
                }
                Spacer()
                Button { openStudio(day) } label: {
                    Label(model.l("openStudio"), systemImage: "macwindow").fixedSize()
                }
                .buttonStyle(ActionPillButton(height: 24))
                .keyboardShortcut("o", modifiers: .command)
                GhostIconButton(symbol: "gearshape", title: model.l("settings"), size: 24, action: openSettings)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(palette.sidebar)
        }
        .frame(width: 392, height: 430)
        .background(palette.canvas)
        .foregroundStyle(palette.primaryInk)
        .environment(\.colorScheme, effectiveScheme)
        .onChange(of: editing?.id) { _, _ in model.hasUnsavedEdit = editing != nil && editText != editing?.text }
        .onChange(of: editText) { _, _ in model.hasUnsavedEdit = editing != nil && editText != editing?.text }
        .onDisappear { model.hasUnsavedEdit = false }
    }

    private func submitDraft() {
        if model.append(draft.wrappedValue, day: day, splitLines: false, isTask: composeAsTask) {
            composeAsTask = false
        }
    }
}
