import Foundation

public enum JournalError: Error, LocalizedError, Equatable, Sendable {
    case futureDate, empty, tooLong, missingEntry, invalidDate, unsupportedSchema, invalidData
    public var errorDescription: String? {
        switch self {
        case .futureDate: return "Future dates cannot be changed yet."
        case .empty: return "Write at least one line."
        case .tooLong: return "An entry may contain at most 4,000 characters."
        case .missingEntry: return "The entry no longer exists."
        case .invalidDate: return "Invalid calendar date."
        case .unsupportedSchema: return "This journal was created by a newer app version."
        case .invalidData: return "The journal contains invalid data."
        }
    }
}

public enum DayMood: String, Codable, CaseIterable, Identifiable, Sendable {
    case great, happy, calm, reflective, tired
    public var id: String { rawValue }
    public var symbol: String {
        switch self {
        case .great: return "sun.max.fill"
        case .happy: return "sparkles"
        case .calm: return "leaf.fill"
        case .reflective: return "moon.stars.fill"
        case .tired: return "cloud.fill"
        }
    }
    public var rgb: UInt32 {
        switch self {
        case .great: return 0xF59E0B
        case .happy: return 0xEC4899
        case .calm: return 0x10B981
        case .reflective: return 0x6366F1
        case .tired: return 0x64748B
        }
    }
}

public struct Day: RawRepresentable, Codable, Hashable, Comparable, Identifiable, Sendable {
    public let rawValue: String
    public var id: String { rawValue }
    public init(rawValue: String) { self.rawValue = rawValue }
    public static func < (lhs: Day, rhs: Day) -> Bool { lhs.rawValue < rhs.rawValue }
    public init(_ date: Date, calendar: Calendar = .journal) {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        self.rawValue = String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
    }
    public func date(calendar: Calendar = .journal) -> Date? {
        let p = rawValue.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3, rawValue.count == 10,
              let d = calendar.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 12)),
              Day(d, calendar: calendar) == self else { return nil }
        return d
    }
    public func adding(days: Int, calendar: Calendar = .journal) -> Day {
        guard let date = date(calendar: calendar), let next = calendar.date(byAdding: .day, value: days, to: date) else { return self }
        return Day(next, calendar: calendar)
    }
    public func adding(months: Int, calendar: Calendar = .journal) -> Day {
        guard let date = date(calendar: calendar), let next = calendar.date(byAdding: .month, value: months, to: date) else { return self }
        return Day(next, calendar: calendar)
    }
    public func week(calendar: Calendar = .journal) -> [Day] {
        guard let date = date(calendar: calendar) else { return [] }
        let weekday = calendar.component(.weekday, from: date)
        let monday = adding(days: -((weekday + 5) % 7), calendar: calendar)
        return (0..<7).map { monday.adding(days: $0, calendar: calendar) }
    }
    public func monthDays(calendar: Calendar = .journal) -> [Day] {
        guard let date = date(calendar: calendar),
              let range = calendar.range(of: .day, in: .month, for: date) else { return [] }
        let comps = calendar.dateComponents([.year, .month], from: date)
        return range.compactMap { dayNum in
            calendar.date(from: DateComponents(year: comps.year, month: comps.month, day: dayNum, hour: 12))
                .map { Day($0, calendar: calendar) }
        }
    }
    public var year: Int { Int(rawValue.prefix(4)) ?? 2026 }
    public var month: Int { Int(rawValue.dropFirst(5).prefix(2)) ?? 1 }
    public var dayOfMonth: Int { Int(rawValue.suffix(2)) ?? 1 }
}

public extension Calendar {
    static var journal: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.locale = Locale(identifier: "en_US_POSIX")
        c.timeZone = .current
        c.firstWeekday = 2
        return c
    }
}

public struct Entry: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public var text: String
    public let createdAt: Date
    public var modifiedAt: Date
    public var isStarred: Bool?
    public var isTask: Bool?
    public var isCompleted: Bool?
    public var attachments: [String]?

    public init(
        id: UUID = UUID(),
        text: String,
        at date: Date,
        isStarred: Bool? = nil,
        isTask: Bool? = nil,
        isCompleted: Bool? = nil,
        attachments: [String]? = nil
    ) {
        self.id = id
        self.text = text
        self.createdAt = date
        self.modifiedAt = date
        self.isStarred = isStarred == true ? true : nil
        self.isTask = isTask == true ? true : nil
        self.isCompleted = (isTask == true && isCompleted == true) ? true : nil
        self.attachments = (attachments?.isEmpty == false) ? attachments : nil
    }

    public var starred: Bool { isStarred ?? false }
    public var task: Bool { isTask ?? false }
    public var completed: Bool { task && (isCompleted ?? false) }
    public var mediaFiles: [String] { attachments ?? [] }

    /// Extracts `#tag` tokens (supporting CJK, Japanese, Latin, digits, `_`, `-`), ignoring hex colors and markdown headings.
    public var tags: [String] {
        var result: [String] = []
        var seen = Set<String>()
        let scalars = Array(text.unicodeScalars)
        var i = 0
        while i < scalars.count {
            if scalars[i] == "#" {
                let prevIsBoundary = (i == 0) || CharacterSet.whitespacesAndNewlines.contains(scalars[i - 1])
                if prevIsBoundary {
                    var j = i + 1
                    while j < scalars.count {
                        let s = scalars[j]
                        if CharacterSet.alphanumerics.contains(s) || s == "_" || s == "-" {
                            j += 1
                        } else {
                            break
                        }
                    }
                    if j > i + 1 {
                        let raw = String(String.UnicodeScalarView(scalars[(i + 1)..<j]))
                        let isHexColor = raw.count == 6 && raw.allSatisfy { $0.isASCII && $0.isHexDigit }
                        if !isHexColor {
                            let canonical = raw.lowercased()
                            if seen.insert(canonical).inserted {
                                result.append(raw)
                            }
                        }
                        i = j
                        continue
                    }
                }
            }
            i += 1
        }
        return result
    }

    public static func isValidAttachmentName(_ name: String) -> Bool {
        guard !name.isEmpty, name.count <= 128, !name.contains("/"), !name.contains("\\"), !name.contains(".."), !name.hasPrefix(".") else {
            return false
        }
        return true
    }
}

public struct JournalStats: Equatable, Sendable {
    public let currentStreak: Int
    public let longestStreak: Int
    public let totalEntries: Int
    public let activeDays: Int
    public let openTasks: Int
    public let completedTasks: Int
    public let starredCount: Int
    public let photoCount: Int
    public let moodCounts: [DayMood: Int]
}

public struct MemoryItem: Equatable, Identifiable, Sendable {
    public enum Kind: String, Sendable { case yearAgo, monthAgo, weekAgo }
    public let day: Day
    public let kind: Kind
    public let yearsAgo: Int
    public let entries: [Entry]
    public var id: String { day.rawValue }
}

public struct Journal: Codable, Equatable, Sendable {
    public private(set) var schemaVersion = 1
    public private(set) var entries: [String: [Entry]] = [:]
    public private(set) var dayColors: [String: DayColor]?
    public private(set) var dayMoods: [String: DayMood]?
    public private(set) var arrangements: [String: [String]] = [:]
    /// Retained for v0.1.0 file compatibility; historical dates are editable.
    public private(set) var latestObservedDay: Day?
    public init() {}

    public func validate(calendar: Calendar = .journal) throws {
        guard schemaVersion == 1 else { throw JournalError.unsupportedSchema }
        if let latestObservedDay, latestObservedDay.date(calendar: calendar) == nil { throw JournalError.invalidData }
        for (key, color) in dayColors ?? [:] {
            guard Day(rawValue: key).date(calendar: calendar) != nil, color.rgb <= 0xFFFFFF else { throw JournalError.invalidData }
        }
        for key in (dayMoods ?? [:]).keys {
            guard Day(rawValue: key).date(calendar: calendar) != nil else { throw JournalError.invalidData }
        }
        var ids = Set<UUID>()
        for (key, values) in entries {
            guard Day(rawValue: key).date(calendar: calendar) != nil else { throw JournalError.invalidData }
            for entry in values {
                let hasText = !entry.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                let hasMedia = !(entry.attachments ?? []).isEmpty
                guard ids.insert(entry.id).inserted,
                      (hasText || hasMedia),
                      entry.text.count <= 4_000,
                      entry.createdAt.timeIntervalSince1970.isFinite,
                      entry.modifiedAt >= entry.createdAt,
                      (entry.attachments ?? []).allSatisfy(Entry.isValidAttachmentName) else {
                    throw JournalError.invalidData
                }
            }
        }
        for (week, order) in arrangements {
            let monday = Day(rawValue: week)
            guard monday.date(calendar: calendar) != nil, monday.week(calendar: calendar).first == monday,
                  order.count <= 7, Set(order).count == order.count,
                  order.allSatisfy({ monday.week(calendar: calendar).map(\.rawValue).contains($0) }) else { throw JournalError.invalidData }
        }
    }

    @discardableResult
    public mutating func observe(_ now: Date, calendar: Calendar = .journal) -> Bool {
        let day = Day(now, calendar: calendar)
        if latestObservedDay == nil || day > latestObservedDay! { latestObservedDay = day; return true }
        return false
    }

    public func canEdit(_ day: Day, now: Date, calendar: Calendar = .journal) -> Bool {
        let today = Day(now, calendar: calendar)
        return day.date(calendar: calendar) != nil && day <= today
    }

    public func records(on day: Day) -> [Entry] { entries[day.rawValue] ?? [] }

    public struct SearchMatch: Equatable, Identifiable, Sendable {
        public let day: Day
        public let entries: [Entry]
        public var id: String { day.rawValue }
    }

    private static func parseLineItem(_ raw: String, forceTask: Bool) -> (text: String, isTask: Bool, isCompleted: Bool) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        for prefix in ["- [ ] ", "* [ ] ", "[ ] ", "[] "] {
            if trimmed.hasPrefix(prefix) {
                return (String(trimmed.dropFirst(prefix.count)).trimmingCharacters(in: .whitespaces), true, false)
            }
        }
        for prefix in ["- [x] ", "- [X] ", "* [x] ", "* [X] ", "[x] ", "[X] "] {
            if trimmed.hasPrefix(prefix) {
                return (String(trimmed.dropFirst(prefix.count)).trimmingCharacters(in: .whitespaces), true, true)
            }
        }
        return (trimmed, forceTask, false)
    }

    public mutating func append(
        _ text: String,
        on day: Day,
        now: Date,
        splitLines: Bool = true,
        isTask: Bool = false,
        isStarred: Bool = false,
        attachments: [String] = [],
        calendar: Calendar = .journal
    ) throws {
        guard canEdit(day, now: now, calendar: calendar) else { throw JournalError.futureDate }
        guard attachments.allSatisfy(Entry.isValidAttachmentName) else { throw JournalError.invalidData }

        let rawItems: [String]
        if splitLines {
            rawItems = text.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        } else {
            let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
            rawItems = value.isEmpty ? [] : [value]
        }

        if rawItems.isEmpty && attachments.isEmpty {
            throw JournalError.empty
        }

        if rawItems.isEmpty && !attachments.isEmpty {
            observe(now, calendar: calendar)
            entries[day.rawValue, default: []].append(
                Entry(text: "", at: now, isStarred: isStarred, isTask: isTask, isCompleted: false, attachments: attachments)
            )
            return
        }

        let parsed = rawItems.map { Self.parseLineItem($0, forceTask: isTask) }
        guard parsed.allSatisfy({ !$0.text.isEmpty || !attachments.isEmpty }) else { throw JournalError.empty }
        guard parsed.allSatisfy({ $0.text.count <= 4_000 }) else { throw JournalError.tooLong }

        observe(now, calendar: calendar)
        for (idx, item) in parsed.enumerated() {
            let entry = Entry(
                text: item.text,
                at: now,
                isStarred: isStarred ? true : nil,
                isTask: item.isTask ? true : nil,
                isCompleted: item.isCompleted ? true : nil,
                attachments: (idx == 0 && !attachments.isEmpty) ? attachments : nil
            )
            entries[day.rawValue, default: []].append(entry)
        }
    }

    public mutating func edit(_ id: UUID, text: String, on day: Day, now: Date, calendar: Calendar = .journal) throws {
        guard canEdit(day, now: now, calendar: calendar) else { throw JournalError.futureDate }
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let index = entries[day.rawValue]?.firstIndex(where: { $0.id == id }) else { throw JournalError.missingEntry }
        let hasMedia = !(entries[day.rawValue]![index].attachments ?? []).isEmpty
        guard !value.isEmpty || hasMedia else { throw JournalError.empty }
        guard value.count <= 4_000 else { throw JournalError.tooLong }
        observe(now, calendar: calendar)
        entries[day.rawValue]![index].text = value
        entries[day.rawValue]![index].modifiedAt = max(now, entries[day.rawValue]![index].createdAt)
    }

    public mutating func toggleStar(_ id: UUID, on day: Day, now: Date, calendar: Calendar = .journal) throws {
        guard canEdit(day, now: now, calendar: calendar) else { throw JournalError.futureDate }
        guard let index = entries[day.rawValue]?.firstIndex(where: { $0.id == id }) else { throw JournalError.missingEntry }
        observe(now, calendar: calendar)
        let next = !entries[day.rawValue]![index].starred
        entries[day.rawValue]![index].isStarred = next ? true : nil
    }

    public mutating func toggleTask(_ id: UUID, on day: Day, now: Date, calendar: Calendar = .journal) throws {
        guard canEdit(day, now: now, calendar: calendar) else { throw JournalError.futureDate }
        guard let index = entries[day.rawValue]?.firstIndex(where: { $0.id == id }) else { throw JournalError.missingEntry }
        observe(now, calendar: calendar)
        let next = !entries[day.rawValue]![index].task
        entries[day.rawValue]![index].isTask = next ? true : nil
        if !next { entries[day.rawValue]![index].isCompleted = nil }
    }

    public mutating func toggleTaskCompleted(_ id: UUID, on day: Day, now: Date, calendar: Calendar = .journal) throws {
        guard canEdit(day, now: now, calendar: calendar) else { throw JournalError.futureDate }
        guard let index = entries[day.rawValue]?.firstIndex(where: { $0.id == id }) else { throw JournalError.missingEntry }
        observe(now, calendar: calendar)
        entries[day.rawValue]![index].isTask = true
        let next = !entries[day.rawValue]![index].completed
        entries[day.rawValue]![index].isCompleted = next ? true : nil
        entries[day.rawValue]![index].modifiedAt = max(now, entries[day.rawValue]![index].createdAt)
    }

    public mutating func addAttachment(_ filename: String, to id: UUID, on day: Day, now: Date, calendar: Calendar = .journal) throws {
        guard canEdit(day, now: now, calendar: calendar) else { throw JournalError.futureDate }
        guard Entry.isValidAttachmentName(filename) else { throw JournalError.invalidData }
        guard let index = entries[day.rawValue]?.firstIndex(where: { $0.id == id }) else { throw JournalError.missingEntry }
        observe(now, calendar: calendar)
        var list = entries[day.rawValue]![index].attachments ?? []
        if !list.contains(filename) { list.append(filename) }
        entries[day.rawValue]![index].attachments = list
    }

    public mutating func removeAttachment(_ filename: String, from id: UUID, on day: Day, now: Date, calendar: Calendar = .journal) throws {
        guard canEdit(day, now: now, calendar: calendar) else { throw JournalError.futureDate }
        guard let index = entries[day.rawValue]?.firstIndex(where: { $0.id == id }) else { throw JournalError.missingEntry }
        var list = entries[day.rawValue]![index].attachments ?? []
        list.removeAll { $0 == filename }
        let hasText = !entries[day.rawValue]![index].text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        guard hasText || !list.isEmpty else { throw JournalError.empty }
        observe(now, calendar: calendar)
        entries[day.rawValue]![index].attachments = list.isEmpty ? nil : list
    }

    @discardableResult
    public mutating func remove(_ id: UUID, on day: Day, now: Date, calendar: Calendar = .journal) throws -> (entry: Entry, index: Int) {
        guard canEdit(day, now: now, calendar: calendar) else { throw JournalError.futureDate }
        guard let index = entries[day.rawValue]?.firstIndex(where: { $0.id == id }) else { throw JournalError.missingEntry }
        observe(now, calendar: calendar)
        let removed = entries[day.rawValue]!.remove(at: index)
        if entries[day.rawValue]?.isEmpty == true {
            entries.removeValue(forKey: day.rawValue)
        }
        return (removed, index)
    }

    public mutating func insert(_ entry: Entry, at index: Int, on day: Day, now: Date, calendar: Calendar = .journal) throws {
        guard canEdit(day, now: now, calendar: calendar) else { throw JournalError.futureDate }
        let hasText = !entry.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let hasMedia = !(entry.attachments ?? []).isEmpty
        guard hasText || hasMedia else { throw JournalError.empty }
        guard entry.text.count <= 4_000 else { throw JournalError.tooLong }
        guard entry.createdAt.timeIntervalSince1970.isFinite, entry.modifiedAt >= entry.createdAt else { throw JournalError.invalidData }
        guard (entry.attachments ?? []).allSatisfy(Entry.isValidAttachmentName) else { throw JournalError.invalidData }
        let duplicate = entries.values.contains { list in list.contains { $0.id == entry.id } }
        guard !duplicate else { throw JournalError.invalidData }
        observe(now, calendar: calendar)
        var list = entries[day.rawValue] ?? []
        let target = min(max(0, index), list.count)
        list.insert(entry, at: target)
        entries[day.rawValue] = list
    }

    // MARK: - Moods & Colors

    public func mood(on day: Day) -> DayMood? { dayMoods?[day.rawValue] }

    public mutating func setMood(_ mood: DayMood?, on day: Day, now: Date, calendar: Calendar = .journal) throws {
        guard canEdit(day, now: now, calendar: calendar) else { throw JournalError.futureDate }
        if let mood {
            if dayMoods == nil { dayMoods = [:] }
            dayMoods?[day.rawValue] = mood
        } else {
            dayMoods?.removeValue(forKey: day.rawValue)
            if dayMoods?.isEmpty == true { dayMoods = nil }
        }
    }

    public func color(on day: Day, calendar: Calendar = .journal) -> DayColor {
        dayColors?[day.rawValue] ?? DayColor.automatic(for: day, calendar: calendar)
    }

    public mutating func setColor(_ color: DayColor, on day: Day, calendar: Calendar = .journal) throws {
        guard day.date(calendar: calendar) != nil else { throw JournalError.invalidDate }
        guard color.rgb <= 0xFFFFFF else { throw JournalError.invalidData }
        if dayColors == nil { dayColors = [:] }
        dayColors?[day.rawValue] = color
    }

    public mutating func randomizeColor(on day: Day, calendar: Calendar = .journal) throws {
        let current = color(on: day, calendar: calendar).rgb
        let next = DayColor.palette.filter { $0 != current }.randomElement()!
        try setColor(DayColor(rgb: next, isCustom: false), on: day, calendar: calendar)
    }

    // MARK: - Search, Tags, Timeline, Stats & Memories

    public func search(_ query: String) -> [SearchMatch] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        let matches: (String) -> Bool = { $0.range(of: trimmed, options: [.caseInsensitive, .diacriticInsensitive], locale: .current) != nil }
        return entries.compactMap { key, list in
            guard !list.isEmpty else { return nil }
            let matched = matches(key) ? list : list.filter { matches($0.text) }
            guard !matched.isEmpty else { return nil }
            return SearchMatch(day: Day(rawValue: key), entries: matched)
        }.sorted { $0.day > $1.day }
    }

    public func allTags() -> [(tag: String, count: Int)] {
        var counts: [String: (display: String, count: Int)] = [:]
        for list in entries.values {
            for entry in list {
                for tag in entry.tags {
                    let key = tag.lowercased()
                    if let existing = counts[key] {
                        counts[key] = (existing.display, existing.count + 1)
                    } else {
                        counts[key] = (tag, 1)
                    }
                }
            }
        }
        return counts.values
            .map { (tag: $0.display, count: $0.count) }
            .sorted { $0.count != $1.count ? $0.count > $1.count : $0.tag.localizedCaseInsensitiveCompare($1.tag) == .orderedAscending }
    }

    public func timeline(
        query: String = "",
        tag: String? = nil,
        mood filterMood: DayMood? = nil,
        starredOnly: Bool = false,
        tasksOnly: Bool = false,
        openTasksOnly: Bool = false,
        photosOnly: Bool = false
    ) -> [SearchMatch] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let targetTag = tag?.lowercased()

        return entries.compactMap { key, list -> SearchMatch? in
            guard !list.isEmpty else { return nil }
            let day = Day(rawValue: key)
            if let filterMood, mood(on: day) != filterMood { return nil }
            let dateMatchesQuery = !q.isEmpty && key.range(of: q, options: [.caseInsensitive, .diacriticInsensitive]) != nil
            let filtered = list.filter { entry in
                if let targetTag, !entry.tags.contains(where: { $0.lowercased() == targetTag }) { return false }
                if starredOnly && !entry.starred { return false }
                if openTasksOnly && !(entry.task && !entry.completed) { return false }
                if tasksOnly && !entry.task { return false }
                if photosOnly && entry.mediaFiles.isEmpty { return false }
                if !q.isEmpty && !dateMatchesQuery {
                    return entry.text.range(of: q, options: [.caseInsensitive, .diacriticInsensitive], locale: .current) != nil
                }
                return true
            }
            guard !filtered.isEmpty else { return nil }
            return SearchMatch(day: day, entries: filtered)
        }.sorted { $0.day > $1.day }
    }

    public func stats(asOf today: Day, calendar: Calendar = .journal) -> JournalStats {
        let activeDayList = entries
            .compactMap { key, list -> Day? in list.isEmpty ? nil : Day(rawValue: key) }
            .filter { $0 <= today }
            .sorted()
        let activeSet = Set(activeDayList)

        // Current streak: counts backward from today (or yesterday if today not logged yet)
        var currentStreak = 0
        var cursor = activeSet.contains(today) ? today : today.adding(days: -1, calendar: calendar)
        while activeSet.contains(cursor) {
            currentStreak += 1
            cursor = cursor.adding(days: -1, calendar: calendar)
        }

        // Longest streak across history
        var longestStreak = 0
        var run = 0
        var previous: Day?
        for d in activeDayList {
            if let prev = previous, prev.adding(days: 1, calendar: calendar) == d {
                run += 1
            } else {
                run = 1
            }
            longestStreak = max(longestStreak, run)
            previous = d
        }

        var totalEntries = 0, openTasks = 0, completedTasks = 0, starredCount = 0, photoCount = 0
        for list in entries.values {
            totalEntries += list.count
            for entry in list {
                if entry.task {
                    if entry.completed { completedTasks += 1 } else { openTasks += 1 }
                }
                if entry.starred { starredCount += 1 }
                photoCount += entry.mediaFiles.count
            }
        }

        var moodCounts: [DayMood: Int] = [:]
        for m in (dayMoods ?? [:]).values {
            moodCounts[m, default: 0] += 1
        }

        return JournalStats(
            currentStreak: currentStreak,
            longestStreak: longestStreak,
            totalEntries: totalEntries,
            activeDays: activeDayList.count,
            openTasks: openTasks,
            completedTasks: completedTasks,
            starredCount: starredCount,
            photoCount: photoCount,
            moodCounts: moodCounts
        )
    }

    public func memories(for today: Day, calendar: Calendar = .journal) -> [MemoryItem] {
        var results: [MemoryItem] = []
        let monthDaySuffix = String(today.rawValue.suffix(6)) // "-MM-DD"
        let yearAgoMatches = entries
            .filter { $0.key.hasSuffix(monthDaySuffix) && $0.key < today.rawValue && !$0.value.isEmpty }
            .sorted { $0.key > $1.key }
        for (key, list) in yearAgoMatches {
            let d = Day(rawValue: key)
            results.append(MemoryItem(day: d, kind: .yearAgo, yearsAgo: max(1, today.year - d.year), entries: list))
        }
        let monthAgo = today.adding(months: -1, calendar: calendar)
        if monthAgo < today, !records(on: monthAgo).isEmpty, !results.contains(where: { $0.day == monthAgo }) {
            results.append(MemoryItem(day: monthAgo, kind: .monthAgo, yearsAgo: 0, entries: records(on: monthAgo)))
        }
        let weekAgo = today.adding(days: -7, calendar: calendar)
        if weekAgo < today, !records(on: weekAgo).isEmpty, !results.contains(where: { $0.day == weekAgo }) {
            results.append(MemoryItem(day: weekAgo, kind: .weekAgo, yearsAgo: 0, entries: records(on: weekAgo)))
        }
        return results
    }

    // MARK: - Legacy Arrangements Compatibility & Markdown Export

    public func arranged(_ days: [Day], week: Day) -> [Day] {
        let saved = arrangements[week.rawValue] ?? []
        return saved.compactMap { raw in days.first { $0.rawValue == raw } } + days.filter { !saved.contains($0.rawValue) }
    }

    public mutating func arrange(_ days: [Day], week: Day, calendar: Calendar = .journal) throws {
        let valid = week.week(calendar: calendar)
        guard valid.first == week, days.count <= 7, Set(days).count == days.count, days.allSatisfy(valid.contains) else { throw JournalError.invalidDate }
        arrangements[week.rawValue] = days.map(\.rawValue)
    }

    public mutating func tidy(week: Day) { arrangements.removeValue(forKey: week.rawValue) }

    public func markdown(days: [Day], title: String) -> String {
        var blocks = ["# \(title)"]
        for day in days {
            let list = records(on: day)
            guard !list.isEmpty else { continue }
            let lines = list.map { entry -> String in
                let prefix: String
                if entry.task {
                    prefix = entry.completed ? "- [x] " : "- [ ] "
                } else {
                    prefix = "- "
                }
                let star = entry.starred ? "★ " : ""
                let body = entry.text.replacingOccurrences(of: "\n", with: "\n  ")
                return prefix + star + body
            }.joined(separator: "\n")
            blocks.append("## \(day.rawValue)\n\n" + lines)
        }
        return blocks.joined(separator: "\n\n") + "\n"
    }

    public func markdown(week: Day, calendar: Calendar = .journal) -> String {
        let days = week.week(calendar: calendar)
        let title = "\(days.first?.rawValue ?? week.rawValue) — \(days.last?.rawValue ?? week.rawValue)"
        return markdown(days: days, title: title)
    }
}
