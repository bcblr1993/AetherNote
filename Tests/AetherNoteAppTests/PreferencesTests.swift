import Foundation
import Testing
import AetherNoteCore
@testable import AetherNote

@Test func legacyPreferencesKeepUserChoicesAndDefaults() throws {
    let data = Data(#"{"language":"ja","material":"paper","showWeekends":true,"motion":false,"edgeReveal":true,"reminders":false,"pinned":true}"#.utf8)
    let prefs = try JSONDecoder().decode(Preferences.self, from: data)
    #expect(prefs.language == .ja && prefs.material == .paper && prefs.appearance == .system)
    #expect(prefs.showMenuBarIcon && !prefs.motion && !prefs.reminders)

    let fresh = try JSONDecoder().decode(Preferences.self, from: Data("{}".utf8))
    #expect(fresh.material == .glass && fresh.appearance == .system && fresh.showMenuBarIcon)
}

@Test @MainActor func bringDraftToTodayMovesDraftAndClearsSourceDay() throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }
    let now = ISO8601DateFormatter().date(from: "2026-12-26T12:00:00Z")!
    let model = try AppModel(directory: directory, clock: { now })
    let futureDay = model.today.adding(days: 2)
    var openedDay: Day?
    model.onOpenDay = { openedDay = $0 }
    model.setDraft("future idea", day: futureDay)
    model.bringDraftToToday(from: futureDay)
    #expect(model.drafts[model.today.rawValue] == "future idea")
    #expect(model.drafts[futureDay.rawValue] == nil)
    #expect(openedDay == model.today)
}

@Test @MainActor func restoreJournalReplacesDataAndWritesRollingBackup() throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }
    let now = Day(rawValue: "2026-12-26").date()!
    let model = try AppModel(directory: directory, clock: { now })
    #expect(model.append("initial entry", day: model.today))
    let prior = model.journal

    var imported = Journal()
    let pastDay = Day(rawValue: "2026-10-01")
    try imported.append("restored entry #work", on: pastDay, now: pastDay.date()!)
    try imported.setColor(DayColor(rgb: 0x83A797), on: pastDay)

    #expect(model.restoreJournal(imported))
    #expect(try model.disk.load() == imported)
    let rolling = try JSONDecoder().decode(Journal.self, from: Data(contentsOf: model.disk.backup))
    #expect(rolling == prior)
}

@Test @MainActor func tickAdvancesTodayAcrossMidnight() throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }
    let firstDay = Day(rawValue: "2026-12-25")
    let secondDay = Day(rawValue: "2026-12-26")
    var current = Calendar.journal.date(from: DateComponents(year: 2026, month: 12, day: 25, hour: 23, minute: 59))!
    let model = try AppModel(directory: directory, clock: { current })
    #expect(model.today == firstDay)

    current = Calendar.journal.date(from: DateComponents(year: 2026, month: 12, day: 26, hour: 0, minute: 1))!
    model.tick(sessionActive: true, editing: false, recentlyTyping: false)
    #expect(model.today == secondDay)
    #expect(model.activeDay == secondDay)
}
