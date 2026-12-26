import AppKit
import SwiftUI
import AetherNoteCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSPopoverDelegate, NSMenuItemValidation {
    var model: AppModel!
    var status: NSStatusItem?
    var popover: NSPopover!
    var studioWindow: NSWindow?
    var settingsWindow: NSWindow?
    var timer: Timer?
    var hotkeys: HotkeyManager!
    var sessionActive = true
    var journalLock: Int32 = -1
    var updates: AppUpdates!
    var customDataDirectory: String?
    var updateRestartRequested = false

    private var relaunchFile: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("AetherNote/update-relaunch.json")
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        let args = ProcessInfo.processInfo.arguments
        let resumedDirectory: String?
        do {
            resumedDirectory = try UpdateRelaunch.consume(
                from: relaunchFile,
                applicationPath: Bundle.main.bundleURL.path,
                now: Date()
            )
        } catch {
            let alert = NSAlert()
            alert.messageText = "AetherNote"
            alert.informativeText = error.localizedDescription
            alert.runModal()
            NSApp.terminate(nil)
            return
        }

        let explicitDirectory = args.firstIndex(of: "--data-dir")
            .flatMap { args.indices.contains($0 + 1) ? args[$0 + 1] : nil } ?? resumedDirectory
        customDataDirectory = explicitDirectory.map { URL(fileURLWithPath: $0, isDirectory: true).standardizedFileURL.path }
        let directory = explicitDirectory.map { URL(fileURLWithPath: $0, isDirectory: true) }
            ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("AetherNote", isDirectory: true)

        do {
            try FileManager.default.createDirectory(
                at: directory,
                withIntermediateDirectories: true,
                attributes: [.posixPermissions: 0o700]
            )
            journalLock = Darwin.open(directory.appendingPathComponent(".writer.lock").path, O_CREAT | O_RDWR, 0o600)
            guard journalLock >= 0, flock(journalLock, LOCK_EX | LOCK_NB) == 0 else {
                NSRunningApplication.runningApplications(withBundleIdentifier: "com.aethernative.AetherNote")
                    .first { $0.processIdentifier != ProcessInfo.processInfo.processIdentifier }?
                    .activate(options: [])
                NSApp.terminate(nil)
                return
            }
            if args.contains("--demo"), explicitDirectory != nil {
                try DemoSeeder.seedIfEmpty(directory: directory)
            }
            model = try AppModel(directory: directory)
        } catch {
            let alert = NSAlert()
            alert.messageText = "AetherNote"
            alert.informativeText = error.localizedDescription + "\n" + directory.path
            alert.addButton(withTitle: "OK")
            alert.runModal()
            NSApp.terminate(nil)
            return
        }

        bindModel()
        updates = AppUpdates()
        updates.willRestart = { [weak self] in self?.updateRestartRequested = true }

        setupPopover()
        syncStatusItem()
        createApplicationMenu()

        hotkeys = HotkeyManager { [weak self] shortcut in
            switch shortcut {
            case .quickCapture: self?.togglePopover()
            case .studio: self?.presentStudio()
            }
        }
        hotkeys.register()

        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(self, selector: #selector(resume), name: NSWorkspace.didWakeNotification, object: nil)
        center.addObserver(self, selector: #selector(resume), name: NSWorkspace.sessionDidBecomeActiveNotification, object: nil)
        center.addObserver(self, selector: #selector(suspend), name: NSWorkspace.willSleepNotification, object: nil)
        center.addObserver(self, selector: #selector(suspend), name: NSWorkspace.sessionDidResignActiveNotification, object: nil)

        timer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }

        if args.contains("--settings") {
            openSettings()
        } else {
            if args.contains("--timeline") || args.contains("--review") {
                model.section = .timeline
            }
            presentStudio()
        }
    }

    private func bindModel() {
        model.onOpenDay = { [weak self] day in self?.openDay(day) }
        model.onOpenSettings = { [weak self] in self?.openSettings() }
        model.onError = { [weak self] message in self?.presentError(message) }
        model.onReminderChanged = { [weak self] in self?.updateStatusIcon() }

        var lastLanguage = model.preferences.language
        var lastMenuBar = model.preferences.showMenuBarIcon
        model.onPreferencesChanged = { [weak self] in
            guard let self else { return }
            if !model.preferences.reminders { model.reminderPending = false }
            if lastMenuBar != model.preferences.showMenuBarIcon {
                lastMenuBar = model.preferences.showMenuBarIcon
                syncStatusItem()
            }
            updateStatusIcon()
            if lastLanguage != model.preferences.language {
                lastLanguage = model.preferences.language
                createApplicationMenu()
                settingsWindow?.title = model.l("settings")
            }
        }
    }

    // MARK: - Menu Bar Quick Capture

    private func syncStatusItem() {
        if model.preferences.showMenuBarIcon {
            if status == nil {
                let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
                item.button?.target = self
                item.button?.action = #selector(statusClicked)
                item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
                status = item
            }
            updateStatusIcon()
        } else if let existing = status {
            NSStatusBar.system.removeStatusItem(existing)
            status = nil
        }
    }

    private func updateStatusIcon() {
        guard let status else { return }
        status.button?.image = NSImage(
            systemSymbolName: model.reminderPending ? "book.closed.fill" : "book.closed",
            accessibilityDescription: "AetherNote"
        )
        status.button?.toolTip = model.reminderPending ? model.l("reminderPrompt") : "AetherNote · ⌃⌥N"
    }

    private func setupPopover() {
        popover = NSPopover()
        popover.behavior = .transient
        popover.animates = !model.reduceMotion
        popover.delegate = self
        popover.contentViewController = NSHostingController(
            rootView: QuickCapturePopoverView(
                close: { [weak self] in self?.popover.performClose(nil) },
                openStudio: { [weak self] day in
                    self?.popover.performClose(nil)
                    self?.openDay(day)
                },
                openSettings: { [weak self] in
                    self?.popover.performClose(nil)
                    self?.openSettings()
                }
            ).environmentObject(model)
        )
        popover.contentSize = NSSize(width: 392, height: 420)
    }

    @objc func statusClicked() {
        if NSApp.currentEvent?.type == .rightMouseUp {
            let menu = NSMenu()
            menu.addItem(withTitle: model.l("quickCaptureMenu"), action: #selector(togglePopover), keyEquivalent: "").target = self
            menu.addItem(withTitle: model.l("openStudio"), action: #selector(presentStudio), keyEquivalent: "").target = self
            menu.addItem(.separator())
            menu.addItem(withTitle: model.l("settings"), action: #selector(openSettings), keyEquivalent: "").target = self
            menu.addItem(withTitle: model.l("checkUpdates"), action: #selector(checkForUpdates), keyEquivalent: "").target = self
            if model.reminderPending {
                menu.addItem(withTitle: model.l("dismiss"), action: #selector(dismissReminder), keyEquivalent: "").target = self
            }
            menu.addItem(.separator())
            menu.addItem(withTitle: model.l("quit"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
            status?.menu = menu
            status?.button?.performClick(nil)
            status?.menu = nil
        } else {
            togglePopover()
        }
    }

    @objc func togglePopover() {
        if popover.isShown {
            popover.performClose(nil)
            return
        }
        guard let button = status?.button else {
            openDay(model.today)
            return
        }
        model.refreshClock()
        model.dismissReminder()
        model.flushDrafts()
        model.focusToken += 1
        popover.animates = !model.reduceMotion
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }

    func popoverDidClose(_ notification: Notification) {
        model.flushDrafts()
    }

    // MARK: - Native macOS Menu Bar

    func createApplicationMenu() {
        let menu = NSMenu()

        // App Menu
        let appItem = NSMenuItem()
        let appSub = NSMenu()
        appSub.addItem(withTitle: model.l("settings"), action: #selector(openSettings), keyEquivalent: ",").target = self
        appSub.addItem(withTitle: model.l("checkUpdates"), action: #selector(checkForUpdates), keyEquivalent: "").target = self
        appSub.addItem(.separator())
        appSub.addItem(withTitle: model.l("quit"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appSub
        menu.addItem(appItem)

        // File Menu
        let fileItem = NSMenuItem(title: model.l("fileMenu"), action: nil, keyEquivalent: "")
        let fileSub = NSMenu(title: model.l("fileMenu"))
        fileSub.addItem(withTitle: model.l("today"), action: #selector(goToday), keyEquivalent: "t").target = self
        fileSub.addItem(withTitle: model.l("quickCaptureMenu"), action: #selector(togglePopover), keyEquivalent: "").target = self
        fileSub.addItem(.separator())
        fileSub.addItem(withTitle: model.l("export"), action: #selector(exportMarkdownAction), keyEquivalent: "e").target = self
        fileSub.addItem(withTitle: model.l("backup"), action: #selector(exportBackupAction), keyEquivalent: "").target = self
        fileSub.addItem(.separator())
        fileSub.addItem(withTitle: model.l("close"), action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        fileItem.submenu = fileSub
        menu.addItem(fileItem)

        // Edit Menu
        let editItem = NSMenuItem(title: model.l("editMenu"), action: nil, keyEquivalent: "")
        let editSub = NSMenu(title: model.l("editMenu"))
        for (name, action, key) in [
            ("undo", Selector(("undo:")), "z"),
            ("cut", #selector(NSText.cut(_:)), "x"),
            ("copyMenu", #selector(NSText.copy(_:)), "c"),
            ("paste", #selector(NSText.paste(_:)), "v"),
            ("selectAll", #selector(NSText.selectAll(_:)), "a")
        ] {
            editSub.addItem(withTitle: model.l(name), action: action, keyEquivalent: key)
        }
        editItem.submenu = editSub
        menu.addItem(editItem)

        // Window Menu
        let winItem = NSMenuItem(title: model.l("windowMenu"), action: nil, keyEquivalent: "")
        let winSub = NSMenu(title: model.l("windowMenu"))
        winSub.addItem(withTitle: model.l("openStudio"), action: #selector(presentStudio), keyEquivalent: "0").target = self
        winItem.submenu = winSub
        menu.addItem(winItem)

        NSApp.mainMenu = menu
    }

    // MARK: - Main Studio & Settings Windows

    @objc func presentStudio() {
        model.refreshClock()
        model.dismissReminder()
        if let studioWindow {
            present(studioWindow)
        } else {
            let window = makeWindow(
                title: "AetherNote",
                size: NSSize(width: 960, height: 660),
                minSize: NSSize(width: 780, height: 540),
                root: MainStudioView(
                    openSettings: { [weak self] in self?.openSettings() },
                    canLeaveEdit: { [weak self] in self?.canLeaveEditor() ?? true }
                ).environmentObject(model)
            )
            studioWindow = window
            present(window)
        }
    }

    func openDay(_ day: Day) {
        if studioWindow?.isVisible == true && day != model.activeDay {
            guard canLeaveEditor() else { return }
        }
        model.openDay(day)
        presentStudio()
    }

    @objc func goToday() { openDay(model.today) }
    @objc func exportMarkdownAction() { model.exportAllMarkdown() }
    @objc func exportBackupAction() { model.exportBackup() }
    @objc func dismissReminder() { model.dismissReminder() }
    @objc func checkForUpdates() { updates.check() }

    @objc func openSettings() {
        if let settingsWindow {
            present(settingsWindow)
        } else {
            let window = makeWindow(
                title: model.l("settings"),
                size: NSSize(width: 680, height: 540),
                minSize: NSSize(width: 640, height: 500),
                root: SettingsView(updates: updates, previewReminder: { [weak self] in
                    guard let self else { return }
                    model.reminderPending = true
                    updateStatusIcon()
                    model.showToast(model.l("reminderPrompt"))
                }).environmentObject(model)
            )
            settingsWindow = window
            present(window)
        }
    }

    private func makeWindow<V: View>(title: String, size: NSSize, minSize: NSSize, root: V) -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = title
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.contentView = NSHostingView(rootView: root)
        window.minSize = minSize
        window.center()
        return window
    }

    private func present(_ window: NSWindow) {
        if window.isMiniaturized { window.deminiaturize(nil) }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func presentError(_ message: String) {
        let alert = NSAlert()
        alert.messageText = model.l("error")
        alert.informativeText = message
        alert.alertStyle = .warning
        alert.addButton(withTitle: model.l("ok"))
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
        model.errorMessage = nil
    }

    func canLeaveEditor() -> Bool {
        guard !model.hasUnsavedEdit else {
            let alert = NSAlert()
            alert.messageText = model.l("unsavedEdit")
            alert.addButton(withTitle: model.l("ok"))
            alert.runModal()
            if let studioWindow { present(studioWindow) }
            return false
        }
        return model.flushDrafts()
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        sender === studioWindow ? canLeaveEditor() : true
    }

    func windowWillClose(_ notification: Notification) {
        model.flushDrafts()
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        menuItem.action == #selector(checkForUpdates) ? updates.canCheck : true
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard model != nil else { return .terminateNow }
        return prepareForUpdateRestart() ? .terminateNow : .terminateCancel
    }

    func prepareForUpdateRestart() -> Bool {
        guard !model.hasUnsavedEdit else {
            let alert = NSAlert()
            alert.messageText = model.l("unsavedUpdateEdit")
            alert.addButton(withTitle: model.l("ok"))
            NSApp.activate(ignoringOtherApps: true)
            alert.runModal()
            if let studioWindow { present(studioWindow) }
            return false
        }
        guard model.flushDrafts() else { return false }
        do {
            if updateRestartRequested, let customDataDirectory {
                try UpdateRelaunch(
                    applicationPath: Bundle.main.bundleURL.path,
                    dataDirectory: customDataDirectory,
                    now: Date()
                ).save(to: relaunchFile)
            }
            return true
        } catch {
            model.errorMessage = model.l("saveError")
            return false
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { presentStudio() }
        return true
    }

    func tick() {
        let typing = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown) < 60
        let editingNow = (studioWindow?.isKeyWindow == true) || popover.isShown
        model.tick(sessionActive: sessionActive, editing: editingNow, recentlyTyping: typing)
    }

    @objc func resume() { sessionActive = true; model.reminder.resumed(at: Date()); tick() }
    @objc func suspend() { sessionActive = false; model.flushDrafts() }

    func applicationWillTerminate(_ notification: Notification) {
        hotkeys?.unregister()
        model?.flushDrafts()
        timer?.invalidate()
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        if journalLock >= 0 { flock(journalLock, LOCK_UN); Darwin.close(journalLock) }
    }
}
