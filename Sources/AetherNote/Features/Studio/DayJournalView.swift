import SwiftUI
import UniformTypeIdentifiers
import AetherNoteCore

/// Clean editorial single-day writing canvas: Mood selector, direct Markdown/Task/#tag entries, and borderless inline composer.
struct DayJournalView: View {
    @EnvironmentObject var model: AppModel
    let day: Day
    var compact: Bool = false
    @Binding var editing: Entry?
    @Binding var editText: String
    var onSelectTag: (String) -> Void = { _ in }
    var onCancelWindow: () -> Void = {}

    @State private var composeAsTask = false
    @State private var pendingAttachments: [String] = []
    @State private var isDropTargeted = false
    @State private var showColorPopover = false

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    private var palette: Tokens.Palette {
        model.palette(system: scheme, reduceTransparency: reduceTransparency, increasedContrast: contrast == .increased)
    }

    private var records: [Entry] { model.journal.records(on: day) }
    private var mood: DayMood? { model.journal.mood(on: day) }
    private var tint: Color { mood?.color ?? model.dayColor(day).tint }
    private var horizontalPadding: CGFloat { compact ? 18 : 36 }
    private var draft: Binding<String> {
        Binding(get: { model.drafts[day.rawValue] ?? "" }, set: { model.setDraft($0, day: day) })
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header
                        .padding(.top, compact ? 14 : 24)
                        .padding(.bottom, compact ? 12 : 18)

                    if !compact && model.canEdit(day) {
                        moodBar
                            .padding(.bottom, 16)
                    }

                    HairlineDivider()

                    if !records.isEmpty {
                        LazyVStack(alignment: .leading, spacing: 0) {
                            ForEach(Array(records.enumerated()), id: \.element.id) { idx, entry in
                                EntryRowView(
                                    entry: entry,
                                    day: day,
                                    compact: compact,
                                    editing: $editing,
                                    editText: $editText,
                                    onTapTag: onSelectTag
                                )
                                if idx < records.count - 1 {
                                    HairlineDivider(inset: compact ? 0 : 66)
                                }
                            }
                        }
                    } else if day > model.today {
                        HStack(spacing: 8) {
                            Image(systemName: "calendar.badge.clock").foregroundStyle(palette.tertiaryInk)
                            Text(model.l("futureHint")).font(.system(size: 14)).foregroundStyle(palette.secondaryInk)
                        }
                        .padding(.vertical, 32)
                    }

                    // Seamless Borderless Inline Composer directly on the page
                    if editing == nil && model.canEdit(day) {
                        if !records.isEmpty {
                            HairlineDivider(inset: compact ? 0 : 66)
                        }
                        inlineComposer
                            .padding(.top, records.isEmpty ? 12 : 10)
                            .id("composer")
                    } else if editing == nil && !draft.wrappedValue.isEmpty {
                        legacyDraftNotice.padding(.top, 14)
                    }

                    Spacer(minLength: compact ? 20 : 48)
                }
                .padding(.horizontal, horizontalPadding)
            }
            .onChange(of: records.count) { _, _ in
                withAnimation(model.reduceMotion ? nil : .easeOut(duration: 0.18)) {
                    proxy.scrollTo("composer", anchor: .bottom)
                }
            }
            .onDrop(of: [.fileURL, .image], isTargeted: $isDropTargeted) { providers in
                handleDrop(providers)
            }
            .overlay {
                if isDropTargeted && model.canEdit(day) {
                    RoundedRectangle(cornerRadius: Tokens.Radius.lg, style: .continuous)
                        .strokeBorder(palette.accent, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                        .background(palette.accent.opacity(0.06), in: RoundedRectangle(cornerRadius: Tokens.Radius.lg, style: .continuous))
                        .padding(12)
                        .allowsHitTesting(false)
                }
            }
        }
    }

    // MARK: - Editorial Header

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .center, spacing: 10) {
                    Text(model.editorialDate(day))
                        .font(.system(size: compact ? 20 : 28, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(palette.primaryInk)

                    Button { showColorPopover.toggle() } label: {
                        Circle()
                            .fill(model.dayColor(day).tint)
                            .frame(width: 10, height: 10)
                            .padding(4)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .help(model.l("dayColor"))
                    .popover(isPresented: $showColorPopover, arrowEdge: .bottom) {
                        DayColorPicker(day: day).environmentObject(model)
                    }

                    if day == model.today {
                        StatusPill(text: model.l("today"), accent: true, tint: tint)
                    }
                }

                Text("\(model.fullWeekday(day)) · \(day.rawValue)")
                    .font(.system(size: compact ? 11.5 : 12.5, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(palette.tertiaryInk)
            }

            Spacer(minLength: 8)

            if !compact {
                HStack(spacing: 4) {
                    GhostIconButton(symbol: "chevron.left", title: model.l("prevDay"), size: 26) {
                        model.openDay(day.adding(days: -1))
                    }
                    if day != model.today {
                        Button(model.l("today")) { model.openToday() }
                            .buttonStyle(ActionPillButton(height: 24))
                    }
                    GhostIconButton(symbol: "chevron.right", title: model.l("nextDay"), size: 26) {
                        if day < model.today { model.openDay(day.adding(days: 1)) }
                    }
                    .disabled(day >= model.today)

                    if !records.isEmpty {
                        Rectangle().fill(palette.hairline).frame(width: 0.5, height: 14).padding(.horizontal, 4)
                        GhostIconButton(symbol: "doc.on.doc", title: model.l("copy"), size: 26) {
                            model.copy(records.map(\.text).joined(separator: "\n"))
                        }
                        GhostIconButton(symbol: "square.and.arrow.up", title: model.l("exportDay"), size: 26) {
                            model.exportDay(day)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Quiet Daily Mood Strip

    private var moodBar: some View {
        HStack(spacing: 6) {
            ForEach(DayMood.allCases) { item in
                let selected = mood == item
                Button { model.setMood(item, day: day) } label: {
                    HStack(spacing: 5) {
                        Image(systemName: item.symbol)
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(selected ? item.color : palette.tertiaryInk)
                        Text(model.l(item.titleKey))
                            .font(.system(size: 11.5, weight: selected ? .semibold : .medium))
                            .foregroundStyle(selected ? palette.primaryInk : palette.secondaryInk)
                    }
                    .padding(.horizontal, 9)
                    .frame(height: 26)
                    .background(
                        RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous)
                            .fill(selected ? item.color.opacity(0.14) : palette.surface.opacity(0.75))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous)
                            .strokeBorder(selected ? item.color.opacity(0.45) : palette.hairline, lineWidth: selected ? 1 : 0.5)
                    )
                }
                .buttonStyle(.plain)
            }
            Spacer()
            if !records.isEmpty {
                Text(model.entryCount(records.count))
                    .font(.system(size: 11.5, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(palette.tertiaryInk)
            }
        }
    }

    // MARK: - Borderless Inline Composer

    private var inlineComposer: some View {
        let trimmed = draft.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let lines = draft.wrappedValue.components(separatedBy: .newlines)
        let nonEmptyLines = lines.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.count
        let dynamicHeight = min(140, max(36, CGFloat(max(lines.count, 1)) * 24 + 12))

        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: compact ? 9 : 12) {
                if !compact {
                    Text(model.l("nowLabel"))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(palette.tertiaryInk.opacity(0.75))
                        .frame(width: 54, alignment: .trailing)
                        .padding(.top, 7)
                }

                Button { composeAsTask.toggle() } label: {
                    Image(systemName: composeAsTask ? "circle" : "plus")
                        .font(.system(size: composeAsTask ? 14 : 10.5, weight: composeAsTask ? .medium : .bold))
                        .foregroundStyle(composeAsTask || !trimmed.isEmpty ? palette.accent : palette.tertiaryInk)
                        .frame(width: compact ? 15 : 16, height: 22)
                }
                .buttonStyle(.plain)
                .padding(.top, 2)
                .help(model.l("toggleTask"))
                .keyboardShortcut("t", modifiers: [.command, .shift])

                ZStack(alignment: .topLeading) {
                    if draft.wrappedValue.isEmpty {
                        Text(model.l(composeAsTask ? "taskPlaceholder" : (records.isEmpty ? "empty" : "placeholder")))
                            .font(.system(size: compact ? 13.5 : 14.5))
                            .foregroundStyle(palette.tertiaryInk)
                            .padding(.top, 4)
                            .allowsHitTesting(false)
                    }
                    LineInput(
                        text: draft,
                        label: model.l("add"),
                        mode: .compose,
                        fontSize: compact ? 13.5 : 14.5,
                        inset: NSSize(width: 0, height: 4),
                        focusToken: model.focusToken,
                        submit: submitDraft,
                        cancel: onCancelWindow,
                        onPasteImage: { img in
                            if let filename = model.importImage(img) {
                                pendingAttachments.append(filename)
                            }
                        }
                    )
                    .frame(height: dynamicHeight)

                    if !compact {
                        HStack {
                            Spacer()
                            GhostIconButton(symbol: "photo.badge.plus", title: model.l("addPhoto"), size: 24) {
                                pendingAttachments.append(contentsOf: model.pickImages())
                            }
                        }
                        .padding(.top, 2)
                    }
                }
            }

            // Pending local photo thumbnails tray
            if !pendingAttachments.isEmpty {
                HStack(spacing: 8) {
                    if !compact { Spacer().frame(width: 66) }
                    ForEach(pendingAttachments, id: \.self) { file in
                        ZStack(alignment: .topTrailing) {
                            if let img = model.attachments.image(for: file) {
                                Image(nsImage: img)
                                    .resizable()
                                    .aspectRatio(contentMode: .fill)
                                    .frame(width: 60, height: 60)
                                    .clipped()
                                    .clipShape(RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous))
                            }
                            Button {
                                pendingAttachments.removeAll { $0 == file }
                                model.attachments.remove(filename: file)
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 14))
                                    .foregroundStyle(Color.white, Color.black.opacity(0.65))
                            }
                            .buttonStyle(.plain)
                            .offset(x: 4, y: -4)
                        }
                    }
                    Spacer()
                }
            }

            if !trimmed.isEmpty || !pendingAttachments.isEmpty {
                HStack(spacing: 8) {
                    if !compact { Spacer().frame(width: 66) }
                    Text(model.l("composerTip"))
                        .font(.system(size: 11))
                        .foregroundStyle(palette.tertiaryInk)
                    if draft.wrappedValue.count >= 3_500 {
                        StatusPill(text: "\(draft.wrappedValue.count) / 4000", accent: draft.wrappedValue.count > 4_000)
                    }
                    Spacer(minLength: 4)
                    if nonEmptyLines > 1 && pendingAttachments.isEmpty {
                        Button {
                            if model.append(draft.wrappedValue, day: day, splitLines: true, isTask: composeAsTask) {
                                composeAsTask = false
                            }
                        } label: {
                            Text("\(model.l("splitAppend")) (\(nonEmptyLines))").fixedSize()
                        }
                        .buttonStyle(ActionPillButton(height: 25))
                    }
                    Button(action: submitDraft) {
                        Label(model.l("saveLine"), systemImage: "return").fixedSize()
                    }
                    .buttonStyle(ActionPillButton(primary: true, height: 25))
                }
                .transition(.opacity)
            }
        }
        .animation(model.reduceMotion ? nil : Tokens.Motion.hover, value: trimmed.isEmpty && pendingAttachments.isEmpty)
    }

    private func submitDraft() {
        if model.append(draft.wrappedValue, day: day, splitLines: false, isTask: composeAsTask, attachments: pendingAttachments) {
            composeAsTask = false
            pendingAttachments = []
        }
    }

    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        guard model.canEdit(day) else { return false }
        var handled = false
        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                handled = true
                provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                    guard let data = item as? Data, let url = URL(dataRepresentation: data, relativeTo: nil) else { return }
                    Task { @MainActor in
                        let saved = model.importImageFiles([url])
                        pendingAttachments.append(contentsOf: saved)
                    }
                }
            }
        }
        return handled
    }

    private var legacyDraftNotice: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(model.l("draft")).font(.system(size: 11.5, weight: .semibold)).foregroundStyle(palette.secondaryInk)
                Text(draft.wrappedValue).font(.system(size: 13)).foregroundStyle(palette.primaryInk).lineLimit(3)
            }
            Spacer()
            Button(model.l("draftToday")) { model.bringDraftToToday(from: day) }
                .buttonStyle(ActionPillButton(primary: true, height: 26))
        }
        .padding(12)
        .insetSurface(radius: Tokens.Radius.md)
    }
}
