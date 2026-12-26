import SwiftUI
import AetherNoteCore

/// Reusable, crisp editorial entry row supporting Markdown rendering, interactive task checkboxes, #tags, starring, inline editing, and hover actions.
struct EntryRowView: View {
    @EnvironmentObject var model: AppModel
    let entry: Entry
    let day: Day
    var compact: Bool = false
    var showDatePrefix: Bool = false
    @Binding var editing: Entry?
    @Binding var editText: String
    var onTapTag: ((String) -> Void)? = nil
    var onOpenDay: ((Day) -> Void)? = nil

    @State private var hovered = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    private var palette: Tokens.Palette {
        model.palette(system: scheme, reduceTransparency: reduceTransparency, increasedContrast: contrast == .increased)
    }

    private var isEditing: Bool { editing?.id == entry.id }
    private var canEdit: Bool { model.canEdit(day) }

    var body: some View {
        if isEditing {
            editView
        } else {
            displayView
        }
    }

    private var editView: some View {
        VStack(alignment: .leading, spacing: 10) {
            LineInput(
                text: $editText,
                label: model.l("edit"),
                mode: .edit,
                fontSize: compact ? 13.5 : 14.5,
                inset: NSSize(width: 10, height: 8),
                focusToken: model.focusToken + entry.id.hashValue,
                submit: { saveEdit() },
                cancel: { editing = nil }
            )
            .frame(height: 88)
            .background(palette.surface, in: RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous)
                    .strokeBorder(palette.accent.opacity(0.65), lineWidth: 1)
            )

            HStack(spacing: 8) {
                Text(model.l("editHint"))
                    .font(.system(size: 11))
                    .foregroundStyle(palette.tertiaryInk)
                Spacer()
                Button(model.l("cancel")) { editing = nil }
                    .buttonStyle(ActionPillButton(height: 26))
                Button(model.l("save")) { saveEdit() }
                    .buttonStyle(ActionPillButton(primary: true, height: 26))
                    .disabled(editText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(.vertical, 10)
    }

    private var displayView: some View {
        HStack(alignment: .top, spacing: compact ? 9 : 12) {
            // Left time column (desktop studio view)
            if !compact {
                VStack(alignment: .trailing, spacing: 2) {
                    Text(model.entryTime(entry.createdAt))
                        .font(.system(size: 11, weight: .medium))
                        .monospacedDigit()
                        .lineLimit(1)
                        .foregroundStyle(palette.tertiaryInk)
                    if entry.modifiedAt > entry.createdAt.addingTimeInterval(60) {
                        Text(model.l("edited"))
                            .font(.system(size: 9.5))
                            .foregroundStyle(palette.tertiaryInk.opacity(0.8))
                    }
                }
                .frame(width: 54, alignment: .trailing)
                .padding(.top, 2.5)
            }

            // Leading bullet or interactive Things-style task checkbox
            if entry.task {
                Button {
                    if canEdit { model.toggleTaskCompleted(entry, day: day) }
                } label: {
                    Image(systemName: entry.completed ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: compact ? 14 : 15, weight: .medium))
                        .foregroundStyle(entry.completed ? palette.accent : palette.tertiaryInk)
                }
                .buttonStyle(.plain)
                .padding(.top, compact ? 2 : 2.5)
                .accessibilityLabel(model.l(entry.completed ? "taskDone" : "taskOpen"))
            } else {
                Circle()
                    .fill(entry.starred ? Color(red: 0.96, green: 0.62, blue: 0.04) : palette.accent.opacity(0.65))
                    .frame(width: 5.5, height: 5.5)
                    .padding(.top, compact ? 7.5 : 8)
            }

            // Content body + #tags + compact metadata
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .top, spacing: 6) {
                    if !entry.text.isEmpty {
                        MarkdownLineText(
                            text: entry.text,
                            fontSize: compact ? 13.5 : 14.5,
                            color: entry.completed ? palette.tertiaryInk : palette.primaryInk,
                            strikethrough: entry.completed
                        )
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    if entry.starred && !hovered {
                        Image(systemName: "star.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(Color(red: 0.96, green: 0.62, blue: 0.04))
                            .padding(.top, 4)
                    }
                }

                if !entry.mediaFiles.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(entry.mediaFiles, id: \.self) { file in
                                Button { model.openLightbox(filename: file, day: day) } label: {
                                    Group {
                                        if let img = model.attachments.image(for: file) {
                                            Image(nsImage: img)
                                                .resizable()
                                                .aspectRatio(contentMode: .fill)
                                        } else {
                                            palette.surface
                                                .overlay(Image(systemName: "photo").foregroundStyle(palette.tertiaryInk))
                                        }
                                    }
                                    .frame(width: compact ? 64 : 84, height: compact ? 64 : 84)
                                    .clipped()
                                    .clipShape(RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous)
                                            .strokeBorder(palette.hairline, lineWidth: 0.5)
                                    )
                                }
                                .buttonStyle(.plain)
                                .help(model.l("previewPhoto"))
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }

                if !entry.tags.isEmpty || compact || showDatePrefix {
                    HStack(spacing: 6) {
                        if showDatePrefix, let onOpenDay {
                            Button { onOpenDay(day) } label: {
                                Text(day.rawValue)
                                    .font(.system(size: 10.5, weight: .medium))
                                    .monospacedDigit()
                                    .foregroundStyle(palette.secondaryInk)
                            }
                            .buttonStyle(.plain)
                        }
                        if compact {
                            Text(model.entryTime(entry.createdAt))
                                .font(.system(size: 10.5))
                                .monospacedDigit()
                                .foregroundStyle(palette.tertiaryInk)
                        }
                        ForEach(entry.tags, id: \.self) { tag in
                            TagChip(tag: tag, action: onTapTag.map { fn in { fn(tag) } })
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .overlay(alignment: .topTrailing) {
            // Floating hover action pill (takes zero width when idle!)
            if canEdit && editing == nil && hovered {
                HStack(spacing: 2) {
                    GhostIconButton(
                        symbol: entry.starred ? "star.fill" : "star",
                        title: model.l("star"),
                        active: entry.starred,
                        activeColor: Color(red: 0.96, green: 0.62, blue: 0.04),
                        size: 23
                    ) { model.toggleStar(entry, day: day) }

                    if !compact {
                        GhostIconButton(
                            symbol: entry.task ? "checklist.checked" : "checklist",
                            title: model.l("toggleTask"),
                            active: entry.task,
                            size: 23
                        ) { model.toggleTask(entry, day: day) }

                        GhostIconButton(symbol: "pencil", title: model.l("edit"), size: 23) {
                            editing = entry
                            editText = entry.text
                        }
                    }

                    GhostIconButton(symbol: "doc.on.doc", title: model.l("copy"), size: 23) {
                        model.copy(entry.text)
                    }

                    GhostIconButton(symbol: "trash", title: model.l("delete"), size: 23) {
                        model.remove(entry, day: day, allowUndo: true)
                    }
                }
                .padding(.horizontal, 4)
                .padding(.vertical, 2)
                .background(palette.elevated, in: RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous).strokeBorder(palette.hairline, lineWidth: 0.5))
                .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
                .padding(.top, compact ? 6 : 8)
                .transition(.opacity)
            }
        }
        .padding(.vertical, compact ? 8 : 11)
        .contentShape(Rectangle())
        .onHover { hovered = $0 }
        .animation(model.reduceMotion ? nil : Tokens.Motion.hover, value: hovered)
        .onTapGesture(count: 2) {
            guard canEdit, editing == nil else { return }
            editing = entry
            editText = entry.text
        }
    }

    private func saveEdit() {
        if model.edit(entry, text: editText, day: day) {
            editing = nil
        }
    }
}
