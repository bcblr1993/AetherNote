import AppKit
import SwiftUI
import UniformTypeIdentifiers
import AetherNoteCore

enum MaterialStyle: String, Codable, CaseIterable, Identifiable {
    case glass, paper, white
    var id: String { rawValue }
}

enum WorkspaceMode: String, Hashable {
    case day
    case week
}

struct DeletedEntryUndo: Equatable {
    let entry: Entry
    let day: Day
    let index: Int
}

struct Preferences: Codable {
    var language = Language.system
    var material = MaterialStyle.glass
    var showWeekends = false
    var motion = true
    var edgeReveal = false
    var lineEnabled = true
    var reminders = true
    var pinned = false

    init() {}
    private enum CodingKeys: String, CodingKey {
        case language, material, showWeekends, motion, edgeReveal, lineEnabled, reminders, pinned
    }
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        language = try values.decodeIfPresent(Language.self, forKey: .language) ?? .system
        material = try values.decodeIfPresent(MaterialStyle.self, forKey: .material) ?? .glass
        showWeekends = try values.decodeIfPresent(Bool.self, forKey: .showWeekends) ?? false
        motion = try values.decodeIfPresent(Bool.self, forKey: .motion) ?? true
        edgeReveal = try values.decodeIfPresent(Bool.self, forKey: .edgeReveal) ?? false
        lineEnabled = try values.decodeIfPresent(Bool.self, forKey: .lineEnabled) ?? true
        reminders = try values.decodeIfPresent(Bool.self, forKey: .reminders) ?? true
        pinned = try values.decodeIfPresent(Bool.self, forKey: .pinned) ?? false
    }
}

@MainActor final class AppModel: ObservableObject {
    let disk: JournalDisk
    let clock: () -> Date
    @Published private(set) var journal: Journal
    @Published var preferences: Preferences { didSet { savePreferences(); onPreferencesChanged?() } }
    private(set) var now: Date
    @Published private(set) var today: Day
    @Published var week: Day
    @Published var activeDay: Day
    @Published var workspaceMode: WorkspaceMode = .day
    @Published var editorSession = 0
    @Published var captureSession = 0
    @Published var errorMessage: String? {
        didSet {
            guard let message = errorMessage, let onError else { return }
            DispatchQueue.main.async { [weak self] in
                guard let self, self.errorMessage == message else { return }
                onError(message)
            }
        }
    }
    @Published var toast: String?
    @Published var pendingUndo: DeletedEntryUndo?
    @Published var reminderPending = false
    @Published var drafts: [String: String] = [:]
    var hasUnsavedEdit = false
    var isDraggingLine = false
    var reminder: ReminderPolicy
    var onPreferencesChanged: (() -> Void)?
    var onReminderChanged: (() -> Void)?
    var onOpenDay: ((Day) -> Void)?
    var onReturnToWeek: ((Day) -> Void)?
    var onOpenReview: ((Day?) -> Void)?
    var onOpenSettings: (() -> Void)?
    var onOpenCapture: (() -> Void)?
    var onError: ((String) -> Void)?
    private var draftSave: DispatchWorkItem?
    private var toastTask: Task<Void, Never>?
    private var undoTask: Task<Void, Never>?
    private var weekdayFormatters: [Language: DateFormatter] = [:]
    private var fullWeekdayFormatters: [Language: DateFormatter] = [:]
    private var timeFormatters: [Language: DateFormatter] = [:]

    init(directory: URL, clock: @escaping () -> Date = Date.init) throws {
        disk = JournalDisk(directory: directory); self.clock = clock
        let initial = clock(); let initialDay = Day(initial)
        now = initial; today = initialDay; week = initialDay.week().first!; activeDay = initialDay
        reminder = ReminderPolicy(startedAt: initial)
        journal = try disk.load()
        let prefsURL = directory.appendingPathComponent("preferences.json")
        preferences = (try? JSONDecoder().decode(Preferences.self, from: Data(contentsOf: prefsURL))) ?? Preferences()
        drafts = (try? JSONDecoder().decode([String: String].self, from: Data(contentsOf: directory.appendingPathComponent("drafts.json")))) ?? [:]
        if journal.observe(initial) { try disk.save(journal) }
    }
    var l: (String) -> String { { Copy.text($0, self.preferences.language) } }
    var reduceMotion: Bool { !preferences.motion || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
    var allWeekDays: [Day] { week.week() }
    var visibleDays: [Day] {
        journal.arranged(
            allWeekDays.filter {
                preferences.showWeekends || (allWeekDays.firstIndex(of: $0) ?? 0) < 5 || !journal.records(on: $0).isEmpty || $0 == today
            },
            week: week
        )
    }
    var isCurrentWeek: Bool { week == today.week().first }

    func weekday(_ day: Day) -> String {
        guard let date = day.date() else { return day.rawValue }
        let resolved = preferences.language.resolved
        let formatter = weekdayFormatters[resolved] ?? {
            let f = DateFormatter(); f.locale = resolved.locale; f.dateFormat = "EEE"
            weekdayFormatters[resolved] = f; return f
        }()
        return formatter.string(from: date)
    }

    func fullWeekday(_ day: Day) -> String {
        guard let date = day.date() else { return day.rawValue }
        let resolved = preferences.language.resolved
        let formatter = fullWeekdayFormatters[resolved] ?? {
            let f = DateFormatter(); f.locale = resolved.locale; f.dateFormat = "EEEE"
            fullWeekdayFormatters[resolved] = f; return f
        }()
        return formatter.string(from: date)
    }

    func entryTime(_ date: Date) -> String {
        let resolved = preferences.language.resolved
        let formatter = timeFormatters[resolved] ?? {
            let f = DateFormatter(); f.locale = resolved.locale; f.timeStyle = .short; f.dateStyle = .none
            timeFormatters[resolved] = f; return f
        }()
        return formatter.string(from: date)
    }

    func entryCount(_ count: Int) -> String { "\(count) \(l(count == 1 ? "entry" : "entries"))" }
    func shortDate(_ day: Day) -> String { String(day.rawValue.suffix(5)).replacingOccurrences(of: "-", with: "/") }

    func weekLabel(for weekStart: Day, today: Day) -> String {
        let days = weekStart.week()
        guard let start = days.first, let end = days.last else { return shortDate(weekStart) }
        let currentYear = today.rawValue.prefix(4), startYear = start.rawValue.prefix(4), endYear = end.rawValue.prefix(4)
        if startYear != endYear { return "\(startYear)/\(shortDate(start)) — \(endYear)/\(shortDate(end))" }
        if startYear != currentYear { return "\(startYear)/\(shortDate(start)) — \(shortDate(end))" }
        return "\(shortDate(start)) — \(shortDate(end))"
    }
    var weekLabel: String { weekLabel(for: week, today: today) }
    func canEdit(_ day: Day) -> Bool { journal.canEdit(day, now: clock()) }

    func refreshClock(_ date: Date? = nil) {
        let current = date ?? clock()
        let currentDay = Day(current)
        let oldToday = today
        now = current
        if currentDay != oldToday {
            today = currentDay
            if week == oldToday.week().first { week = currentDay.week().first! }
        }
    }

    func tick(sessionActive: Bool, editing: Bool, recentlyTyping: Bool) {
        let current = clock()
        refreshClock(current)
        if journal.latestObservedDay == nil || today > journal.latestObservedDay! {
            transact { $0.observe(current) }
        }
        reminder.enabled = preferences.reminders
        if reminder.isDue(at: current, sessionActive: sessionActive, isEditing: editing, recentlyTyping: recentlyTyping) {
            reminder.reminded(at: current); reminderPending = true; onReminderChanged?()
        }
    }

    @discardableResult func transact(_ change: (inout Journal) throws -> Void) -> Bool {
        do {
            var next = journal; try change(&next); try disk.save(next); journal = next; return true
        } catch let error as JournalError {
            switch error {
            case .futureDate: errorMessage = l("futureError")
            case .empty: errorMessage = l("emptyError")
            case .tooLong: errorMessage = l("longError")
            default: errorMessage = error.localizedDescription
            }
        } catch { errorMessage = l("saveError") + "\n" + error.localizedDescription }
        return false
    }

    @discardableResult func append(_ text: String, day: Day, splitLines: Bool = false) -> Bool {
        let date = clock()
        guard transact({ try $0.append(text, on: day, now: date, splitLines: splitLines) }) else { return false }
        refreshClock(date); drafts[day.rawValue] = nil; flushDrafts(); didRecord(); return true
    }

    @discardableResult func edit(_ entry: Entry, text: String, day: Day) -> Bool {
        guard transact({ try $0.edit(entry.id, text: text, on: day, now: clock()) }) else { return false }
        didRecord(); return true
    }

    func remove(_ entry: Entry, day: Day, allowUndo: Bool = true) {
        var removed: (entry: Entry, index: Int)?
        guard transact({ removed = try $0.remove(entry.id, on: day, now: clock()) }) else { return }
        if allowUndo, let removed {
            undoTask?.cancel()
            pendingUndo = DeletedEntryUndo(entry: removed.entry, day: day, index: removed.index)
            undoTask = Task {
                try? await Task.sleep(for: .seconds(6))
                if !Task.isCancelled { pendingUndo = nil }
            }
        }
    }

    @discardableResult func undoDelete() -> Bool {
        guard let undo = pendingUndo else { return false }
        undoTask?.cancel()
        guard transact({ try $0.insert(undo.entry, at: undo.index, on: undo.day, now: clock()) }) else { return false }
        pendingUndo = nil
        showToast(l("entryRestored"))
        return true
    }

    func dismissUndo() {
        undoTask?.cancel()
        pendingUndo = nil
    }

    func selectDay(_ day: Day, switchToDayMode: Bool = true) {
        if let weekStart = day.week().first { week = weekStart }
        activeDay = day
        if switchToDayMode { workspaceMode = .day }
        editorSession += 1
    }

    func didRecord() { reminder.recorded(at: clock()); reminderPending = false; onReminderChanged?() }
    func dismissReminder() { reminder.reminded(at: clock()); reminderPending = false; onReminderChanged?() }

    func setDraft(_ value: String, day: Day) {
        drafts[day.rawValue] = value.isEmpty ? nil : value
        draftSave?.cancel()
        let task = DispatchWorkItem { [weak self] in self?.flushDrafts() }
        draftSave = task
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: task)
    }

    @discardableResult func flushDrafts() -> Bool { writePrivate(drafts, name: "drafts.json") }
    func savePreferences() { writePrivate(preferences, name: "preferences.json") }

    @discardableResult private func writePrivate<T: Encodable>(_ value: T, name: String) -> Bool {
        do {
            try FileManager.default.createDirectory(at: disk.directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            let url = disk.directory.appendingPathComponent(name)
            try JSONEncoder().encode(value).write(to: url, options: .atomic)
            try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
            return true
        } catch { errorMessage = l("saveError"); return false }
    }

    func dayColor(_ day: Day) -> DayColor { journal.color(on: day) }
    func setColor(_ rgb: UInt32, day: Day) { _ = transact { try $0.setColor(DayColor(rgb: rgb), on: day) } }
    func randomizeColor(_ day: Day) { _ = transact { try $0.randomizeColor(on: day) } }

    func reorder(_ day: Day, to target: Day) {
        var order = visibleDays
        guard let a = order.firstIndex(of: day), let b = order.firstIndex(of: target), a != b else { return }
        order.remove(at: a); order.insert(day, at: b)
        _ = transact { try $0.arrange(order, week: week) }
    }

    func move(_ day: Day, by offset: Int) {
        let days = visibleDays
        guard let i = days.firstIndex(of: day), days.indices.contains(i + offset) else { return }
        reorder(day, to: days[i + offset])
    }

    func tidy() { if transact({ $0.tidy(week: week) }) { showToast(l("tidied")) } }

    func returnToCurrentWeek() {
        refreshClock()
        week = today.week().first!
    }

    func jumpTo(date: Date) {
        let day = Day(date)
        week = day.week().first!
    }

    func navigateWeek(_ offset: Int) { week = week.adding(days: 7 * offset) }
    func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        showToast(l("copied"))
    }

    func showToast(_ text: String) {
        toastTask?.cancel()
        toast = text
        toastTask = Task {
            try? await Task.sleep(for: .seconds(2.2))
            if !Task.isCancelled { toast = nil }
        }
    }

    func exportWeek() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "md") ?? .plainText]
        panel.nameFieldStringValue = "AetherNote-\(week.rawValue).md"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try journal.markdown(week: week).write(to: url, atomically: true, encoding: .utf8)
            showToast(l("exported"))
        } catch { errorMessage = error.localizedDescription }
    }

    func exportBackup() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "AetherNote-backup-\(today.rawValue).json"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(journal).write(to: url, options: .atomic)
            showToast(l("backedUp"))
        } catch { errorMessage = error.localizedDescription }
    }

    @discardableResult func restoreJournal(_ imported: Journal) -> Bool {
        guard transact({ $0 = imported }) else { return false }
        dismissUndo()
        showToast(l("restored"))
        return true
    }

    func importBackup() {
        guard !hasUnsavedEdit else { errorMessage = l("unsavedEdit"); return }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let imported: Journal
        do {
            let data = try Data(contentsOf: url)
            imported = try JSONDecoder().decode(Journal.self, from: data)
            try imported.validate()
        } catch {
            errorMessage = l("restoreInvalid") + "\n" + error.localizedDescription
            return
        }
        let nonEmptyDays = imported.entries.values.filter { !$0.isEmpty }.count
        let totalEntries = imported.entries.values.reduce(0) { $0 + $1.count }
        let alert = NSAlert()
        alert.messageText = l("restore")
        alert.informativeText = "\(l("restoreWarning"))\n\n\(nonEmptyDays) · \(entryCount(totalEntries))"
        alert.alertStyle = .warning
        alert.addButton(withTitle: l("restoreConfirm"))
        alert.addButton(withTitle: l("cancel"))
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        _ = restoreJournal(imported)
    }

    func bringDraftToToday(from day: Day) {
        guard let draft = drafts[day.rawValue], !draft.isEmpty else { return }
        refreshClock()
        let current = today
        if day != current {
            let existing = drafts[current.rawValue] ?? ""
            setDraft(existing.isEmpty ? draft : existing + "\n" + draft, day: current)
            drafts[day.rawValue] = nil
            flushDrafts()
        }
        onOpenDay?(current)
    }
}
