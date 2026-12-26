import Foundation
import Testing
@testable import AetherNoteCore

private func date(_ value: String) -> Date { ISO8601DateFormatter().date(from: value)! }
private var utc: Calendar { var c = Calendar.journal; c.timeZone = TimeZone(secondsFromGMT: 0)!; return c }

@Test func multilineAppendAndUnicode() throws {
    var j = Journal(); let now = date("2026-10-12T10:00:00Z"), day = Day(now, calendar: utc)
    try j.append("第一件事\n\n 日本語の記録 \r\nDone ✅", on: day, now: now, calendar: utc)
    #expect(j.records(on: day).map(\.text) == ["第一件事", "日本語の記録", "Done ✅"])
    #expect(Set(j.records(on: day).map(\.id)).count == 3)
}

@Test func pastDaySupportsAppendEditAndDeleteAfterMidnight() throws {
    let before = date("2026-10-12T23:59:59Z"), after = date("2026-10-13T00:00:00Z"), day = Day(before, calendar: utc)
    var j = Journal(); try j.append("original", on: day, now: before, calendar: utc)
    let original = j.records(on: day)[0]
    j.observe(after, calendar: utc)
    try j.append("added later", on: day, now: after, calendar: utc)
    try j.edit(original.id, text: "corrected", on: day, now: after, calendar: utc)
    #expect(j.records(on: day)[0].createdAt == original.createdAt)
    #expect(j.records(on: day)[0].modifiedAt == after)
    #expect(j.records(on: day).map(\.text) == ["corrected", "added later"])
    try j.remove(original.id, on: day, now: after, calendar: utc)
    #expect(j.records(on: day).map(\.text) == ["added later"])
    #expect(j.records(on: Day(after, calendar: utc)).isEmpty)
}

@Test func legacyHighWaterMarkDoesNotLockHistoricalRecords() throws {
    let now = date("2026-10-13T10:00:00Z"), old = date("2026-10-12T10:00:00Z"), day = Day(old, calendar: utc)
    var j = Journal(); try j.append("v0.1.0 record", on: day, now: old, calendar: utc); j.observe(now, calendar: utc)
    var reopened = try JSONDecoder().decode(Journal.self, from: JSONEncoder().encode(j))
    #expect(reopened.canEdit(day, now: old, calendar: utc))
    try reopened.edit(reopened.records(on: day)[0].id, text: "edited after upgrade", on: day, now: now, calendar: utc)
    #expect(reopened.records(on: day)[0].text == "edited after upgrade")
}

@Test func futureDatesCannotBeWritten() throws {
    let now = date("2026-10-12T10:00:00Z"); var j = Journal()
    #expect(throws: JournalError.futureDate) { try j.append("future", on: Day(rawValue: "2026-10-13"), now: now, calendar: utc) }
}

@Test func arrangingHistoricalDaysNeverChangesRecords() throws {
    let now = date("2026-10-12T10:00:00Z"), day = Day(now, calendar: utc); var j = Journal()
    try j.append("keep", on: day, now: now, calendar: utc)
    j.observe(date("2026-10-13T10:00:00Z"), calendar: utc)
    let records = j.entries, week = day.week(calendar: utc), reversed = Array(week.reversed())
    try j.arrange(reversed, week: day, calendar: utc)
    #expect(j.arranged(week, week: day) == reversed)
    #expect(j.entries == records)
    j.tidy(week: day)
    #expect(j.arranged(week, week: day) == week)
    #expect(j.entries == records)
    #expect(throws: JournalError.invalidDate) { try j.arrange([day, day], week: day, calendar: utc) }
}

@Test func weekAlwaysHasSevenConsecutiveDaysAcrossYearAndDST() {
    let week = Day(rawValue: "2027-01-01").week(calendar: utc)
    #expect(week.first?.rawValue == "2026-12-28")
    #expect(week.last?.rawValue == "2027-01-03")
    var la = utc; la.timeZone = TimeZone(identifier: "America/Los_Angeles")!
    let dst = Day(rawValue: "2026-11-01").week(calendar: la)
    #expect(dst.count == 7 && Set(dst).count == 7)
    #expect(dst.first?.rawValue == "2026-10-26")
    #expect(Day(rawValue: "2026-02-30").date(calendar: utc) == nil)
}

@Test func oversizedBatchIsAtomic() throws {
    let now = date("2026-10-12T10:00:00Z"), day = Day(now, calendar: utc); var j = Journal()
    #expect(throws: JournalError.tooLong) { try j.append("valid\n" + String(repeating: "a", count: 4001), on: day, now: now, calendar: utc) }
    #expect(j.entries.isEmpty)
    #expect(throws: JournalError.empty) { try j.append(" \n\t", on: day, now: now, calendar: utc) }
}

@Test func diskRoundTripBackupAndCorruptionProtection() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: dir) }
    let disk = JournalDisk(directory: dir), now = date("2026-10-12T10:00:00Z"), day = Day(now)
    var j = Journal(); try j.append("first", on: day, now: now); try disk.save(j)
    let original = j; try j.append("second", on: day, now: now); try disk.save(j)
    #expect(try disk.load() == j)
    #expect(try JSONDecoder().decode(Journal.self, from: Data(contentsOf: disk.backup)) == original)
    let corrupt = Data("not a journal".utf8); try corrupt.write(to: disk.file)
    #expect(throws: (any Error).self) { try disk.load() }
    #expect(throws: (any Error).self) { try disk.save(Journal()) }
    #expect(try Data(contentsOf: disk.file) == corrupt)
}

@Test func remindersRespectActivityAndDoNotCatchUpAfterSleep() {
    let now = date("2026-10-12T10:00:00Z"); var p = ReminderPolicy(startedAt: now)
    let later = now.addingTimeInterval(3600)
    #expect(!p.isDue(at: now.addingTimeInterval(3599), sessionActive: true, isEditing: false, recentlyTyping: false))
    #expect(p.isDue(at: later, sessionActive: true, isEditing: false, recentlyTyping: false))
    #expect(!p.isDue(at: later, sessionActive: false, isEditing: false, recentlyTyping: false))
    #expect(!p.isDue(at: later, sessionActive: true, isEditing: true, recentlyTyping: false))
    #expect(!p.isDue(at: later, sessionActive: true, isEditing: false, recentlyTyping: true))
    p.reminded(at: later)
    #expect(!p.isDue(at: later.addingTimeInterval(1), sessionActive: true, isEditing: false, recentlyTyping: false))
    p.resumed(at: later.addingTimeInterval(7200))
    #expect(!p.isDue(at: later.addingTimeInterval(7201), sessionActive: true, isEditing: false, recentlyTyping: false))
    p.enabled = false
    #expect(!p.isDue(at: later.addingTimeInterval(20000), sessionActive: true, isEditing: false, recentlyTyping: false))
}

@Test func exportIgnoresVisualOrder() throws {
    let a = date("2026-10-12T10:00:00Z"), b = date("2026-10-13T10:00:00Z"), mon = Day(a, calendar: utc); var j = Journal()
    try j.append("Monday", on: mon, now: a, calendar: utc)
    try j.append("Tuesday", on: Day(b, calendar: utc), now: b, calendar: utc)
    try j.arrange(Array(mon.week(calendar: utc).reversed()), week: mon, calendar: utc)
    let output = j.markdown(week: mon, calendar: utc)
    #expect(output.range(of: "Monday")!.lowerBound < output.range(of: "Tuesday")!.lowerBound)
}

@Test func todaysEditDeleteAndMissingEntryAreSafe() throws {
    let now = date("2026-10-12T10:00:00Z"), day = Day(now, calendar: utc); var j = Journal()
    try j.append("original", on: day, now: now, calendar: utc)
    let id = j.records(on: day)[0].id
    try j.edit(id, text: "edited 日本語", on: day, now: now.addingTimeInterval(60), calendar: utc)
    #expect(j.records(on: day)[0].id == id)
    #expect(j.records(on: day)[0].text == "edited 日本語")
    #expect(j.records(on: day)[0].modifiedAt > j.records(on: day)[0].createdAt)
    let snapshot = j
    #expect(throws: JournalError.missingEntry) { try j.edit(UUID(), text: "missing", on: day, now: now, calendar: utc) }
    #expect(j == snapshot)
    try j.remove(id, on: day, now: now, calendar: utc)
    #expect(j.records(on: day).isEmpty)
}

@Test func travelingWestKeepsPastDaysEditable() {
    let instant = date("2026-10-13T01:00:00Z")
    var shanghai = utc; shanghai.timeZone = TimeZone(identifier: "Asia/Shanghai")!
    var la = utc; la.timeZone = TimeZone(identifier: "America/Los_Angeles")!
    var j = Journal(); j.observe(instant, calendar: shanghai)
    #expect(Day(instant, calendar: la).rawValue == "2026-10-12")
    #expect(j.canEdit(Day(instant, calendar: la), now: instant, calendar: la))
}

@Test func recordedActivityDefersReminder() {
    let now = date("2026-10-12T10:00:00Z"); var p = ReminderPolicy(startedAt: now)
    p.recorded(at: now.addingTimeInterval(3590))
    #expect(!p.isDue(at: now.addingTimeInterval(3601), sessionActive: true, isEditing: false, recentlyTyping: false))
    #expect(p.isDue(at: now.addingTimeInterval(7190), sessionActive: true, isEditing: false, recentlyTyping: false))
}

@Test func multilineSingleEntryAndEmptyDayPruning() throws {
    let now = date("2026-10-12T10:00:00Z"), day = Day(now, calendar: utc)
    var j = Journal()
    try j.append("  first line\nsecond line  \n", on: day, now: now, splitLines: false, calendar: utc)
    let items = j.records(on: day)
    #expect(items.count == 1)
    #expect(items[0].text == "first line\nsecond line")
    try j.validate(calendar: utc)
    #expect(j.markdown(week: day, calendar: utc).contains("- first line\n  second line"))
    #expect(throws: JournalError.empty) { try j.append(" \n\t ", on: day, now: now, splitLines: false, calendar: utc) }
    #expect(throws: JournalError.tooLong) { try j.append(String(repeating: "a", count: 4_001), on: day, now: now, splitLines: false, calendar: utc) }
    try j.remove(items[0].id, on: day, now: now, calendar: utc)
    #expect(j.entries[day.rawValue] == nil)
    #expect(j.entries.isEmpty)
}

@Test func searchMatchesEntriesAndDatesNewestFirst() throws {
    let d1 = date("2026-10-10T10:00:00Z"), d2 = date("2026-10-12T10:00:00Z"), d3 = date("2026-10-14T10:00:00Z")
    var j = Journal()
    try j.append("Morning walk", on: Day(d1, calendar: utc), now: d1, calendar: utc)
    try j.append("Afternoon Café notes\nOther task", on: Day(d2, calendar: utc), now: d2, calendar: utc)
    try j.append("Buy coffee beans", on: Day(d3, calendar: utc), now: d3, calendar: utc)
    try j.append("Evening cafe review", on: Day(d3, calendar: utc), now: d3, calendar: utc)

    let textMatches = j.search("cafe")
    #expect(textMatches.map(\.day.rawValue) == ["2026-10-14", "2026-10-12"])
    #expect(textMatches[0].entries.map(\.text) == ["Evening cafe review"])
    #expect(textMatches[1].entries.map(\.text) == ["Afternoon Café notes"])

    let dateMatches = j.search("2026-10-10")
    #expect(dateMatches.count == 1 && dateMatches[0].entries.map(\.text) == ["Morning walk"])
    #expect(j.search("   \n  ").isEmpty)
    #expect(j.search("nonexistent").isEmpty)
}

@Test func removeReturnsEntryAndInsertRestoresExactIdentityAndOrder() throws {
    let t1 = date("2026-10-12T09:00:00Z")
    let t2 = date("2026-10-12T10:00:00Z")
    let t3 = date("2026-10-12T11:00:00Z")
    let day = Day(t1, calendar: utc)
    var j = Journal()
    try j.append("first", on: day, now: t1, calendar: utc)
    try j.append("second", on: day, now: t2, calendar: utc)
    try j.append("third", on: day, now: t3, calendar: utc)

    let target = j.records(on: day)[1]
    let removed = try j.remove(target.id, on: day, now: t3, calendar: utc)
    #expect(removed.entry == target)
    #expect(removed.index == 1)
    #expect(j.records(on: day).map(\.text) == ["first", "third"])

    try j.insert(removed.entry, at: removed.index, on: day, now: t3, calendar: utc)
    #expect(j.records(on: day).map(\.text) == ["first", "second", "third"])
    #expect(j.records(on: day)[1] == target)

    // Duplicate IDs and future dates are rejected.
    #expect(throws: JournalError.invalidData) {
        try j.insert(target, at: 0, on: day, now: t3, calendar: utc)
    }
    #expect(throws: JournalError.futureDate) {
        try j.insert(Entry(text: "future", at: t3), at: 0, on: day.adding(days: 1, calendar: utc), now: t3, calendar: utc)
    }
}

@Test func tagsTasksMoodsStarsStatsAndMemoriesWorkAndStayV1Compatible() throws {
    let d1 = date("2025-12-26T09:00:00Z")
    let d2 = date("2026-12-25T10:00:00Z")
    let d3 = date("2026-12-26T11:00:00Z")
    let day1 = Day(d1, calendar: utc), day2 = Day(d2, calendar: utc), day3 = Day(d3, calendar: utc)

    var j = Journal()
    try j.append("去年今天的难忘瞬间 #生活 #回忆", on: day1, now: d1, splitLines: false, isStarred: true, calendar: utc)
    try j.append("- [ ] 完成架构重构 #工作", on: day2, now: d2, splitLines: false, calendar: utc)
    try j.append("- [x] 整理测试代码 #工作", on: day2, now: d2, splitLines: false, calendar: utc)
    try j.append("发布 **AetherNote 1.0** #工作 #发布 颜色 #709DB9", on: day3, now: d3, splitLines: false, isStarred: true, calendar: utc)
    try j.setMood(.great, on: day3, now: d3, calendar: utc)

    // Tags ignore hex colors (#709DB9) and deduplicate
    let todayEntry = j.records(on: day3)[0]
    #expect(todayEntry.tags == ["工作", "发布"])
    #expect(j.allTags().first?.tag == "工作" && j.allTags().first?.count == 3)

    // Task prefix parsing + toggling
    let openTask = j.records(on: day2)[0]
    let doneTask = j.records(on: day2)[1]
    #expect(openTask.task && !openTask.completed && openTask.text == "完成架构重构 #工作")
    #expect(doneTask.task && doneTask.completed)
    try j.toggleTaskCompleted(openTask.id, on: day2, now: d3, calendar: utc)
    #expect(j.records(on: day2)[0].completed)

    // Star toggle + mood + timeline filters
    #expect(j.timeline(starredOnly: true).count == 2)
    #expect(j.timeline(mood: .great).map(\.day) == [day3])
    #expect(j.timeline(tag: "回忆").map(\.day) == [day1])

    // Streaks & stats & On This Day memories
    let stats = j.stats(asOf: day3, calendar: utc)
    #expect(stats.currentStreak == 2)
    #expect(stats.longestStreak == 2)
    #expect(stats.totalEntries == 4)
    #expect(stats.starredCount == 2)
    #expect(stats.completedTasks == 2 && stats.openTasks == 0)

    let memories = j.memories(for: day3, calendar: utc)
    #expect(memories.count == 1 && memories[0].day == day1 && memories[0].kind == .yearAgo && memories[0].yearsAgo == 1)

    // Round-trip JSON validation
    let decoded = try JSONDecoder().decode(Journal.self, from: JSONEncoder().encode(j))
    try decoded.validate(calendar: utc)
    #expect(decoded == j)
}
