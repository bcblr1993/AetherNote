import AppKit
import SwiftUI
import UniformTypeIdentifiers
import AetherNoteCore

@MainActor
final class AppModel: ObservableObject {
    let disk: JournalDisk
    let store: PrivateJSONStore
    let attachments: AttachmentStore
    let dialogs: any SystemDialogServing
    let clock: () -> Date

    @Published private(set) var journal: Journal
    @Published var preferences: Preferences { didSet { savePreferences(); onPreferencesChanged?() } }
    private(set) var now: Date
    @Published private(set) var today: Day
    @Published var activeDay: Day
    @Published var displayedMonth: Day
    @Published var section: AppSection = .day
    @Published var searchQuery: String = ""
    @Published var selectedMoodFilter: DayMood? = nil
    @Published var focusToken = 0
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
    @Published var lightboxPhoto: (filename: String, day: Day)?
    @Published var reminderPending = false
    @Published var drafts: [String: String] = [:]

    var hasUnsavedEdit = false
    var reminder: ReminderPolicy

    var onPreferencesChanged: (() -> Void)?
    var onReminderChanged: (() -> Void)?
    var onOpenDay: ((Day) -> Void)?
    var onOpenSettings: (() -> Void)?
    var onError: ((String) -> Void)?

    private var draftSave: DispatchWorkItem?
    private var toastTask: Task<Void, Never>?
    private var undoTask: Task<Void, Never>?
    private var weekdayFormatters: [Language: DateFormatter] = [:]
    private var fullWeekdayFormatters: [Language: DateFormatter] = [:]
    private var monthDayFormatters: [Language: DateFormatter] = [:]
    private var monthYearFormatters: [Language: DateFormatter] = [:]
    private var timeFormatters: [Language: DateFormatter] = [:]

    init(
        directory: URL,
        clock: @escaping () -> Date = Date.init,
        dialogs: (any SystemDialogServing)? = nil
    ) throws {
        self.disk = JournalDisk(directory: directory)
        self.store = PrivateJSONStore(directory: directory)
        self.attachments = AttachmentStore(dataDirectory: directory)
        self.dialogs = dialogs ?? SystemDialogService()
        self.clock = clock
        let initial = clock()
        let initialDay = Day(initial)
        now = initial
        today = initialDay
        activeDay = initialDay
        displayedMonth = initialDay
        reminder = ReminderPolicy(startedAt: initial)
        journal = try disk.load()
        preferences = store.load(Preferences.self, filename: "preferences.json") ?? Preferences()
        drafts = store.load([String: String].self, filename: "drafts.json") ?? [:]
        if journal.observe(initial) { try disk.save(journal) }
    }

    var l: (String) -> String { { Copy.text($0, self.preferences.language) } }
    var reduceMotion: Bool { !preferences.motion || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
    var stats: JournalStats { journal.stats(asOf: today) }
    var allTags: [(tag: String, count: Int)] { journal.allTags() }

    func effectiveColorScheme(system: ColorScheme) -> ColorScheme {
        guard preferences.material == .glass else { return .light }
        switch preferences.appearance {
        case .system: return system
        case .light: return .light
        case .dark: return .dark
        }
    }

    func palette(system: ColorScheme, reduceTransparency: Bool, increasedContrast: Bool) -> Tokens.Palette {
        Tokens.Palette.resolve(
            material: preferences.material,
            colorScheme: effectiveColorScheme(system: system),
            reduceTransparency: reduceTransparency,
            increasedContrast: increasedContrast
        )
    }

    // MARK: - Formatting

    func weekday(_ day: Day) -> String {
        guard let date = day.date() else { return day.rawValue }
        let resolved = preferences.language.resolved
        let f = weekdayFormatters[resolved] ?? {
            let df = DateFormatter(); df.locale = resolved.locale; df.dateFormat = "EEE"
            weekdayFormatters[resolved] = df; return df
        }()
        return f.string(from: date)
    }

    func fullWeekday(_ day: Day) -> String {
        guard let date = day.date() else { return day.rawValue }
        let resolved = preferences.language.resolved
        let f = fullWeekdayFormatters[resolved] ?? {
            let df = DateFormatter(); df.locale = resolved.locale; df.dateFormat = "EEEE"
            fullWeekdayFormatters[resolved] = df; return df
        }()
        return f.string(from: date)
    }

    func editorialDate(_ day: Day) -> String {
        guard let date = day.date() else { return day.rawValue }
        let resolved = preferences.language.resolved
        let f = monthDayFormatters[resolved] ?? {
            let df = DateFormatter()
            df.locale = resolved.locale
            df.setLocalizedDateFormatFromTemplate(resolved == .en ? "MMM d" : "MMMMd")
            monthDayFormatters[resolved] = df
            return df
        }()
        return f.string(from: date)
    }

    func monthYearLabel(_ day: Day) -> String {
        guard let date = day.date() else { return day.rawValue }
        let resolved = preferences.language.resolved
        let f = monthYearFormatters[resolved] ?? {
            let df = DateFormatter()
            df.locale = resolved.locale
            df.setLocalizedDateFormatFromTemplate("yMMMM")
            monthYearFormatters[resolved] = df
            return df
        }()
        return f.string(from: date)
    }

    func entryTime(_ date: Date) -> String {
        let resolved = preferences.language.resolved
        let f = timeFormatters[resolved] ?? {
            let df = DateFormatter(); df.locale = resolved.locale; df.timeStyle = .short; df.dateStyle = .none
            timeFormatters[resolved] = df; return df
        }()
        return f.string(from: date)
    }

    func entryCount(_ count: Int) -> String { "\(count) \(l(count == 1 ? "entry" : "entries"))" }
    func shortDate(_ day: Day) -> String { String(day.rawValue.suffix(5)).replacingOccurrences(of: "-", with: "/") }
    func canEdit(_ day: Day) -> Bool { journal.canEdit(day, now: clock()) }

    // MARK: - Clock & Reminders

    func refreshClock(_ date: Date? = nil) {
        let current = date ?? clock()
        let currentDay = Day(current)
        let oldToday = today
        now = current
        if currentDay != oldToday {
            today = currentDay
            if activeDay == oldToday {
                activeDay = currentDay
                displayedMonth = currentDay
            }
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
            reminder.reminded(at: current)
            reminderPending = true
            onReminderChanged?()
        }
    }

    func didRecord() { reminder.recorded(at: clock()); reminderPending = false; onReminderChanged?() }
    func dismissReminder() { reminder.reminded(at: clock()); reminderPending = false; onReminderChanged?() }

    // MARK: - Journal Transactions

    @discardableResult
    func transact(_ change: (inout Journal) throws -> Void) -> Bool {
        do {
            var next = journal
            try change(&next)
            try disk.save(next)
            journal = next
            return true
        } catch let error as JournalError {
            switch error {
            case .futureDate: errorMessage = l("futureError")
            case .empty: errorMessage = l("emptyError")
            case .tooLong: errorMessage = l("longError")
            default: errorMessage = error.localizedDescription
            }
        } catch {
            errorMessage = l("saveError") + "\n" + error.localizedDescription
        }
        return false
    }

    @discardableResult
    func append(
        _ text: String,
        day: Day,
        splitLines: Bool = false,
        isTask: Bool = false,
        isStarred: Bool = false,
        attachments: [String] = []
    ) -> Bool {
        let date = clock()
        guard transact({
            try $0.append(
                text,
                on: day,
                now: date,
                splitLines: splitLines,
                isTask: isTask,
                isStarred: isStarred,
                attachments: attachments
            )
        }) else { return false }
        refreshClock(date)
        drafts[day.rawValue] = nil
        flushDrafts()
        didRecord()
        return true
    }

    @discardableResult
    func edit(_ entry: Entry, text: String, day: Day) -> Bool {
        guard transact({ try $0.edit(entry.id, text: text, on: day, now: clock()) }) else { return false }
        didRecord()
        return true
    }

    func toggleStar(_ entry: Entry, day: Day) {
        _ = transact { try $0.toggleStar(entry.id, on: day, now: clock()) }
    }

    func toggleTask(_ entry: Entry, day: Day) {
        _ = transact { try $0.toggleTask(entry.id, on: day, now: clock()) }
    }

    func toggleTaskCompleted(_ entry: Entry, day: Day) {
        _ = transact { try $0.toggleTaskCompleted(entry.id, on: day, now: clock()) }
    }

    func setMood(_ mood: DayMood?, day: Day) {
        let next: DayMood? = (journal.mood(on: day) == mood) ? nil : mood
        _ = transact { try $0.setMood(next, on: day, now: clock()) }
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

    func importImage(_ image: NSImage) -> String? {
        do {
            return try attachments.save(image: image)
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    func importImageFiles(_ urls: [URL]) -> [String] {
        urls.compactMap { url in
            do { return try attachments.save(fileURL: url) }
            catch { errorMessage = error.localizedDescription; return nil }
        }
    }

    func pickImages() -> [String] {
        importImageFiles(dialogs.chooseImageFiles())
    }

    func openLightbox(filename: String, day: Day) {
        lightboxPhoto = (filename, day)
    }

    @discardableResult
    func undoDelete() -> Bool {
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

    // MARK: - Navigation

    func openDay(_ day: Day) {
        activeDay = day
        displayedMonth = day
        section = .day
        searchQuery = ""
        focusToken += 1
    }

    func openToday() {
        refreshClock()
        openDay(today)
    }

    func shiftDisplayedMonth(_ delta: Int) {
        displayedMonth = displayedMonth.adding(months: delta)
    }

    // MARK: - Drafts, Preferences & Colors

    func setDraft(_ value: String, day: Day) {
        drafts[day.rawValue] = value.isEmpty ? nil : value
        draftSave?.cancel()
        let task = DispatchWorkItem { [weak self] in self?.flushDrafts() }
        draftSave = task
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: task)
    }

    @discardableResult
    func flushDrafts() -> Bool {
        do { try store.save(drafts, filename: "drafts.json"); return true }
        catch { errorMessage = l("saveError"); return false }
    }

    func savePreferences() {
        do { try store.save(preferences, filename: "preferences.json") }
        catch { errorMessage = l("saveError") }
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
        openDay(current)
        onOpenDay?(current)
    }

    func dayColor(_ day: Day) -> DayColor { journal.color(on: day) }
    func setColor(_ rgb: UInt32, day: Day) { _ = transact { try $0.setColor(DayColor(rgb: rgb), on: day) } }
    func randomizeColor(_ day: Day) { _ = transact { try $0.randomizeColor(on: day) } }

    // MARK: - Clipboard, Export & Backup

    func copy(_ text: String) {
        dialogs.copyToPasteboard(text)
        showToast(l("copied"))
    }

    func openDataFolder() { dialogs.openDirectory(disk.directory) }

    func showToast(_ text: String) {
        toastTask?.cancel()
        toast = text
        toastTask = Task {
            try? await Task.sleep(for: .seconds(2.2))
            if !Task.isCancelled { toast = nil }
        }
    }

    func exportDays(_ days: [Day], title: String, defaultFilename: String) {
        let md = journal.markdown(days: days, title: title)
        let result = dialogs.saveFile(
            defaultName: defaultFilename,
            contentType: UTType(filenameExtension: "md") ?? .plainText
        ) { url in
            try md.write(to: url, atomically: true, encoding: .utf8)
        }
        switch result {
        case .success(true): showToast(l("exported"))
        case .success(false): break
        case .failure(let error): errorMessage = error.localizedDescription
        }
    }

    func exportDay(_ day: Day) {
        exportDays([day], title: day.rawValue, defaultFilename: "AetherNote-\(day.rawValue).md")
    }

    func exportMonth(_ day: Day) {
        let days = day.monthDays()
        let prefix = String(day.rawValue.prefix(7))
        exportDays(days, title: monthYearLabel(day), defaultFilename: "AetherNote-\(prefix).md")
    }

    func exportAllMarkdown() {
        let allDays = journal.entries.keys.sorted().map { Day(rawValue: $0) }
        exportDays(allDays, title: "AetherNote", defaultFilename: "AetherNote-journal-\(today.rawValue).md")
    }

    func exportBackup() {
        let snapshot = journal
        let result = dialogs.saveFile(
            defaultName: "AetherNote-backup-\(today.rawValue).json",
            contentType: .json
        ) { url in
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(snapshot).write(to: url, options: .atomic)
        }
        switch result {
        case .success(true): showToast(l("backedUp"))
        case .success(false): break
        case .failure(let error): errorMessage = error.localizedDescription
        }
    }

    @discardableResult
    func restoreJournal(_ imported: Journal) -> Bool {
        guard transact({ $0 = imported }) else { return false }
        dismissUndo()
        showToast(l("restored"))
        return true
    }

    func importBackup() {
        guard !hasUnsavedEdit else { errorMessage = l("unsavedEdit"); return }
        guard let url = dialogs.chooseJSONFile() else { return }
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
        guard dialogs.confirmRestore(
            nonEmptyDays: nonEmptyDays,
            entryCountText: entryCount(totalEntries),
            title: l("restore"),
            warning: l("restoreWarning"),
            confirmTitle: l("restoreConfirm"),
            cancelTitle: l("cancel")
        ) else { return }
        _ = restoreJournal(imported)
    }
}
