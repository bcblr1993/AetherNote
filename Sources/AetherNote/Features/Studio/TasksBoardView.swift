import SwiftUI
import AetherNoteCore

/// Things-3 inspired Tasks view aggregating daily checklist items across the entire journal.
struct TasksBoardView: View {
    @EnvironmentObject var model: AppModel
    @Binding var editing: Entry?
    @Binding var editText: String
    var onOpenDay: (Day) -> Void
    var onSelectTag: (String) -> Void

    @State private var showCompleted = false
    @State private var newTaskText = ""

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    private var palette: Tokens.Palette {
        model.palette(system: scheme, reduceTransparency: reduceTransparency, increasedContrast: contrast == .increased)
    }

    private var matches: [Journal.SearchMatch] {
        model.journal.timeline(
            query: model.searchQuery,
            tasksOnly: true,
            openTasksOnly: !showCompleted
        )
    }

    var body: some View {
        let stats = model.stats

        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(model.l("tasksSection"))
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .foregroundStyle(palette.primaryInk)
                    Text("\(stats.openTasks) \(model.l("taskOpen")) · \(stats.completedTasks) \(model.l("taskDone"))")
                        .font(.system(size: 12.5, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(palette.tertiaryInk)
                }
                Spacer()
                Picker("", selection: $showCompleted) {
                    Text(model.l("taskOpen")).tag(false)
                    Text(model.l("allFilter")).tag(true)
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(width: 170)
            }
            .padding(.horizontal, 36)
            .padding(.top, 24)
            .padding(.bottom, 16)

            // Quick add task directly to Today
            HStack(spacing: 10) {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 15))
                    .foregroundStyle(palette.accent)
                TextField(model.l("addTaskToday"), text: $newTaskText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 14))
                    .onSubmit(submitNewTask)
                if !newTaskText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Button(model.l("saveLine"), action: submitNewTask)
                        .buttonStyle(ActionPillButton(primary: true, height: 24))
                }
            }
            .padding(.horizontal, 14)
            .frame(height: 38)
            .insetSurface(radius: Tokens.Radius.md)
            .padding(.horizontal, 36)
            .padding(.bottom, 16)

            HairlineDivider(inset: 36)

            if matches.isEmpty {
                VStack(spacing: 10) {
                    Spacer()
                    Image(systemName: "checkmark.circle")
                        .font(.system(size: 28, weight: .light))
                        .foregroundStyle(palette.tertiaryInk)
                    Text(model.l("noTasks"))
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(palette.secondaryInk)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 18) {
                        ForEach(matches) { match in
                            VStack(alignment: .leading, spacing: 4) {
                                Button { onOpenDay(match.day) } label: {
                                    Text("\(model.editorialDate(match.day)) · \(model.weekday(match.day))")
                                        .font(.system(size: 12, weight: .semibold))
                                        .monospacedDigit()
                                        .foregroundStyle(palette.secondaryInk)
                                }
                                .buttonStyle(.plain)

                                VStack(alignment: .leading, spacing: 0) {
                                    ForEach(Array(match.entries.enumerated()), id: \.element.id) { idx, entry in
                                        EntryRowView(
                                            entry: entry,
                                            day: match.day,
                                            editing: $editing,
                                            editText: $editText,
                                            onTapTag: onSelectTag
                                        )
                                        if idx < match.entries.count - 1 {
                                            HairlineDivider(inset: 66)
                                        }
                                    }
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 2)
                                .insetSurface(radius: Tokens.Radius.lg)
                            }
                        }
                    }
                    .padding(.horizontal, 36)
                    .padding(.vertical, 20)
                }
            }
        }
    }

    private func submitNewTask() {
        let trimmed = newTaskText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if model.append(trimmed, day: model.today, splitLines: false, isTask: true) {
            newTaskText = ""
        }
    }
}
