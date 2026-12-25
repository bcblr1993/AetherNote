import SwiftUI
import AetherNoteCore

/// Clean editorial single-day page: zero chat-box chrome, direct inline writing, hover actions, and click-to-edit.
struct DaySheetView: View {
    @EnvironmentObject var model: AppModel
    let day: Day
    var compact: Bool = false
    @Binding var editing: Entry?
    @Binding var editText: String
    var onCancelWindow: () -> Void = {}

    @State private var hoveredID: UUID?
    @State private var showColorPopover = false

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

    private var records: [Entry] { model.journal.records(on: day) }
    private var tint: Color { model.dayColor(day).tint }
    private var horizontalPadding: CGFloat { compact ? 20 : 36 }
    private var draft: Binding<String> {
        Binding(get: { model.drafts[day.rawValue] ?? "" }, set: { model.setDraft($0, day: day) })
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    editorialHeader
                        .padding(.top, compact ? 14 : 22)
                        .padding(.bottom, compact ? 14 : 20)

                    // Existing Entries
                    if !records.isEmpty {
                        LazyVStack(alignment: .leading, spacing: 0) {
                            ForEach(Array(records.enumerated()), id: \.element.id) { idx, entry in
                                entryRow(entry)
                                if idx < records.count - 1 {
                                    HairlineDivider(inset: compact ? 0 : 70)
                                }
                            }
                        }
                    } else if day > model.today {
                        futureNotice
                    }

                    // Seamless Borderless Inline Writing Line (directly on the page!)
                    if editing == nil && model.canEdit(day) {
                        if !records.isEmpty {
                            HairlineDivider(inset: compact ? 0 : 70)
                                .padding(.top, 2)
                        }
                        inlineComposer
                            .padding(.top, records.isEmpty ? 6 : 12)
                            .id("composer")
                    } else if editing == nil && !draft.wrappedValue.isEmpty {
                        legacyDraftNotice
                            .padding(.top, 14)
                    }

                    Spacer(minLength: compact ? 24 : 48)
                }
                .padding(.horizontal, horizontalPadding)
            }
            .onChange(of: records.count) { _, _ in
                withAnimation(model.reduceMotion ? nil : .easeOut(duration: 0.18)) {
                    proxy.scrollTo("composer", anchor: .bottom)
                }
            }
        }
    }

    // MARK: - Editorial Day Header

    private var editorialHeader: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .center, spacing: 9) {
                    Text(model.editorialDate(day))
                        .font(.system(size: compact ? 20 : 26, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(palette.primaryInk)

                    // Minimal tactile color dot (replaces bulky "Note color" button)
                    Button { showColorPopover.toggle() } label: {
                        Circle()
                            .fill(tint)
                            .frame(width: compact ? 10 : 12, height: compact ? 10 : 12)
                            .overlay(Circle().strokeBorder(palette.strongBorder.opacity(0.6), lineWidth: 0.5))
                            .padding(4)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .help(model.l("dayColor"))
                    .accessibilityLabel(model.l("dayColor"))
                    .popover(isPresented: $showColorPopover, arrowEdge: .bottom) {
                        DayColorPicker(day: day).environmentObject(model)
                    }

                    if day == model.today {
                        StatusPill(text: model.l("today"), accent: true, tint: tint, showDot: false)
                    }
                }

                Text("\(model.fullWeekday(day)) · \(day.rawValue)")
                    .font(.system(size: compact ? 11.5 : 12.5, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(palette.tertiaryInk)
            }

            Spacer(minLength: 8)

            if !records.isEmpty {
                HStack(spacing: 6) {
                    Text(model.entryCount(records.count))
                        .font(.system(size: 11.5, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(palette.tertiaryInk)

                    GhostIconButton(symbol: "doc.on.doc", title: model.l("copy"), size: 24) {
                        model.copy(records.map(\.text).joined(separator: "\n"))
                    }
                }
            }
        }
    }

    // MARK: - Entry Line Row

    private func entryRow(_ entry: Entry) -> some View {
        let isEditing = editing?.id == entry.id
        let isHovered = hoveredID == entry.id

        return Group {
            if isEditing {
                VStack(alignment: .leading, spacing: 10) {
                    LineInput(
                        text: $editText,
                        label: model.l("edit"),
                        mode: .edit,
                        fontSize: compact ? 14 : 15,
                        inset: NSSize(width: 8, height: 8),
                        focusToken: model.focusToken + entry.id.hashValue,
                        submit: { saveEdit(entry) },
                        cancel: { editing = nil }
                    )
                    .frame(height: 88)
                    .background(palette.surface, in: RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous)
                            .strokeBorder(tint.opacity(0.6), lineWidth: 1)
                    )

                    HStack(spacing: 8) {
                        Text(model.l("editHint"))
                            .font(.system(size: 11))
                            .foregroundStyle(palette.tertiaryInk)
                        Spacer()
                        Button(model.l("cancel")) { editing = nil }
                            .buttonStyle(SubtleButton(height: 26))
                        Button(model.l("save")) { saveEdit(entry) }
                            .buttonStyle(SubtleButton(primary: true, height: 26, accentTint: tint))
                            .disabled(editText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
                .padding(.vertical, 12)
            } else {
                HStack(alignment: .top, spacing: compact ? 10 : 14) {
                    if !compact {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(model.entryTime(entry.createdAt))
                                .font(.system(size: 11.5, weight: .medium))
                                .monospacedDigit()
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                                .foregroundStyle(palette.tertiaryInk)
                            if entry.modifiedAt > entry.createdAt.addingTimeInterval(60) {
                                Text(model.l("edited"))
                                    .font(.system(size: 9.5))
                                    .foregroundStyle(palette.tertiaryInk.opacity(0.8))
                            }
                        }
                        .frame(width: 56, alignment: .trailing)
                        .padding(.top, 3)
                    }

                    Circle()
                        .fill(tint.opacity(0.85))
                        .frame(width: 5.5, height: 5.5)
                        .padding(.top, compact ? 7.5 : 8)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(entry.text)
                            .font(.system(size: compact ? 14 : 15))
                            .lineSpacing(5)
                            .foregroundStyle(palette.primaryInk)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        if compact {
                            Text(model.entryTime(entry.createdAt))
                                .font(.system(size: 10.5))
                                .monospacedDigit()
                                .foregroundStyle(palette.tertiaryInk)
                        }
                    }

                    if model.canEdit(day) && editing == nil {
                        HStack(spacing: 2) {
                            GhostIconButton(symbol: "pencil", title: model.l("edit"), size: 24) {
                                editing = entry
                                editText = entry.text
                            }
                            GhostIconButton(symbol: "doc.on.doc", title: model.l("copy"), size: 24) {
                                model.copy(entry.text)
                            }
                            GhostIconButton(symbol: "trash", title: model.l("delete"), size: 24) {
                                model.remove(entry, day: day, allowUndo: true)
                            }
                        }
                        .opacity(isHovered ? 1 : 0.001)
                        .animation(model.reduceMotion ? nil : Tokens.Motion.hover, value: isHovered)
                    }
                }
                .padding(.vertical, compact ? 9 : 12)
                .contentShape(Rectangle())
                .onHover { hovering in
                    hoveredID = hovering ? entry.id : (hoveredID == entry.id ? nil : hoveredID)
                }
                .onTapGesture(count: 2) {
                    guard model.canEdit(day), editing == nil else { return }
                    editing = entry
                    editText = entry.text
                }
            }
        }
    }

    // MARK: - Borderless Inline Writing Prompt (No Chat Box!)

    private var inlineComposer: some View {
        let trimmed = draft.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let lines = draft.wrappedValue.components(separatedBy: .newlines)
        let nonEmptyLines = lines.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.count
        let dynamicHeight = min(140, max(36, CGFloat(max(lines.count, 1)) * 24 + 12))

        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: compact ? 10 : 14) {
                if !compact {
                    Text(model.l("nowLabel"))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(palette.tertiaryInk.opacity(0.75))
                        .frame(width: 56, alignment: .trailing)
                        .padding(.top, 8)
                }

                Image(systemName: "plus")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(trimmed.isEmpty ? palette.tertiaryInk : tint)
                    .frame(width: 5.5)
                    .padding(.top, 9)

                ZStack(alignment: .topLeading) {
                    if draft.wrappedValue.isEmpty {
                        Text(model.l(records.isEmpty ? "empty" : "placeholder"))
                            .font(.system(size: compact ? 14 : 15))
                            .foregroundStyle(palette.tertiaryInk)
                            .padding(.top, 4)
                            .allowsHitTesting(false)
                    }
                    LineInput(
                        text: draft,
                        label: model.l("add"),
                        mode: .compose,
                        fontSize: compact ? 14 : 15,
                        inset: NSSize(width: 0, height: 4),
                        focusToken: model.focusToken,
                        submit: { _ = model.append(draft.wrappedValue, day: day, splitLines: false) },
                        cancel: onCancelWindow
                    )
                    .frame(height: dynamicHeight)
                }
            }

            // Quiet contextual action bar — ONLY visible while typing!
            if !trimmed.isEmpty {
                HStack(spacing: 8) {
                    if !compact {
                        Spacer().frame(width: 70)
                    }
                    Text(model.l("inputHint"))
                        .font(.system(size: 11))
                        .foregroundStyle(palette.tertiaryInk)
                    if draft.wrappedValue.count >= 3_500 {
                        StatusPill(text: "\(draft.wrappedValue.count) / 4000", accent: draft.wrappedValue.count > 4_000)
                    }
                    Spacer(minLength: 4)
                    if nonEmptyLines > 1 {
                        Button { _ = model.append(draft.wrappedValue, day: day, splitLines: true) } label: {
                            Text("\(model.l("splitAppend")) (\(nonEmptyLines))").fixedSize()
                        }
                        .buttonStyle(SubtleButton(height: 26))
                        .accessibilityIdentifier("split-append")
                    }
                    Button { _ = model.append(draft.wrappedValue, day: day, splitLines: false) } label: {
                        Label(model.l("saveLine"), systemImage: "return").fixedSize()
                    }
                    .buttonStyle(SubtleButton(primary: true, height: 26, accentTint: tint))
                }
                .transition(.opacity)
            }
        }
        .animation(model.reduceMotion ? nil : Tokens.Motion.hover, value: trimmed.isEmpty)
    }

    private var futureNotice: some View {
        HStack(spacing: 10) {
            Image(systemName: "calendar.badge.clock")
                .font(.system(size: 15, weight: .light))
                .foregroundStyle(palette.tertiaryInk)
            Text(model.l("futureHint"))
                .font(.system(size: 14))
                .foregroundStyle(palette.secondaryInk)
        }
        .padding(.vertical, 28)
    }

    private var legacyDraftNotice: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(model.l("draft")).font(.system(size: 11.5, weight: .semibold)).foregroundStyle(palette.secondaryInk)
                Text(draft.wrappedValue).font(.system(size: 13)).foregroundStyle(palette.primaryInk).lineLimit(3)
            }
            Spacer()
            Button(model.l("draftToday")) { model.bringDraftToToday(from: day) }
                .buttonStyle(SubtleButton(primary: true, height: 26))
        }
        .padding(12)
        .insetSurface(radius: Tokens.Radius.md)
    }

    private func saveEdit(_ entry: Entry) {
        if model.edit(entry, text: editText, day: day) {
            editing = nil
        }
    }
}
