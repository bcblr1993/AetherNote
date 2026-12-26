import SwiftUI
import AetherNoteCore

/// Reverse-chronological Timeline, Starred, Tag-filtered, and Global Search stream (Day One / Apple Journal style).
struct TimelineFeedView: View {
    @EnvironmentObject var model: AppModel
    var title: String
    var filterTag: String? = nil
    var starredOnly: Bool = false
    @Binding var editing: Entry?
    @Binding var editText: String
    var onOpenDay: (Day) -> Void
    var onSelectTag: (String) -> Void

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    private var palette: Tokens.Palette {
        model.palette(system: scheme, reduceTransparency: reduceTransparency, increasedContrast: contrast == .increased)
    }

    private var matches: [Journal.SearchMatch] {
        model.journal.timeline(
            query: model.searchQuery,
            tag: filterTag,
            mood: model.selectedMoodFilter,
            starredOnly: starredOnly
        )
    }

    var body: some View {
        let totalCount = matches.reduce(0) { $0 + $1.entries.count }

        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .foregroundStyle(palette.primaryInk)
                    Text("\(matches.count) \(model.l("daysUnit")) · \(model.entryCount(totalCount))")
                        .font(.system(size: 12.5, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(palette.tertiaryInk)
                }
                Spacer()
                if !matches.isEmpty {
                    Button {
                        let days = matches.map(\.day).reversed()
                        model.exportDays(Array(days), title: title, defaultFilename: "AetherNote-\(model.today.rawValue).md")
                    } label: {
                        Label(model.l("export"), systemImage: "square.and.arrow.up").fixedSize()
                    }
                    .buttonStyle(ActionPillButton(height: 28))
                }
            }
            .padding(.horizontal, 36)
            .padding(.top, 24)
            .padding(.bottom, 14)

            // Mood Filter Bar
            if !starredOnly {
                HStack(spacing: 6) {
                    moodFilterPill(nil, label: model.l("allFilter"))
                    ForEach(DayMood.allCases) { m in
                        moodFilterPill(m, label: model.l(m.titleKey))
                    }
                    Spacer()
                }
                .padding(.horizontal, 36)
                .padding(.bottom, 14)
            }

            HairlineDivider(inset: 36)

            if matches.isEmpty {
                VStack(spacing: 10) {
                    Spacer()
                    Image(systemName: starredOnly ? "star" : "text.book.closed")
                        .font(.system(size: 28, weight: .light))
                        .foregroundStyle(palette.tertiaryInk)
                    Text(model.l(!model.searchQuery.isEmpty ? "noSearchResults" : (starredOnly ? "noStarred" : "noEntriesYet")))
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(palette.secondaryInk)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 24) {
                        ForEach(matches) { match in
                            dayGroup(match)
                        }
                    }
                    .padding(.horizontal, 36)
                    .padding(.vertical, 20)
                }
            }
        }
    }

    private func moodFilterPill(_ m: DayMood?, label: String) -> some View {
        let active = model.selectedMoodFilter == m
        return Button { model.selectedMoodFilter = m } label: {
            HStack(spacing: 4) {
                if let m {
                    Image(systemName: m.symbol)
                        .font(.system(size: 10))
                        .foregroundStyle(active ? Color.white : m.color)
                }
                Text(label)
                    .font(.system(size: 11.5, weight: active ? .semibold : .medium))
            }
            .foregroundStyle(active ? Color.white : palette.secondaryInk)
            .padding(.horizontal, 9)
            .frame(height: 24)
            .background(
                Capsule(style: .continuous)
                    .fill(active ? (m?.color ?? palette.accent) : palette.surface)
            )
        }
        .buttonStyle(.plain)
    }

    private func dayGroup(_ match: Journal.SearchMatch) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Button { onOpenDay(match.day) } label: {
                    HStack(spacing: 7) {
                        Circle()
                            .fill(model.journal.mood(on: match.day)?.color ?? model.dayColor(match.day).tint)
                            .frame(width: 7, height: 7)
                        Text(model.editorialDate(match.day))
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(palette.primaryInk)
                        Text("\(model.weekday(match.day)) · \(match.day.rawValue)")
                            .font(.system(size: 12))
                            .monospacedDigit()
                            .foregroundStyle(palette.tertiaryInk)
                    }
                }
                .buttonStyle(.plain)

                if let mood = model.journal.mood(on: match.day) {
                    StatusPill(text: model.l(mood.titleKey), accent: true, tint: mood.color)
                }

                Spacer()

                GhostIconButton(symbol: "arrow.up.right", title: model.l("openDay"), size: 24) {
                    onOpenDay(match.day)
                }
            }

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
            .padding(.vertical, 4)
            .insetSurface(radius: Tokens.Radius.lg)
        }
    }
}
