import AppKit
import SwiftUI
import AetherNoteCore

final class FloatingPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSPopoverDelegate, NSMenuItemValidation {
    var model: AppModel!
    var status: NSStatusItem!
    var popover: NSPopover!
    var line: FloatingPanel!
    var notebook: NSWindow?
    var settings: NSWindow?
    var focus = ClotheslineFocus()
    var returningToLine = false
    var timer: Timer?
    var hotkeys: HotkeyManager!
    var edgeReveal: EdgeRevealController!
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
        NSApp.setActivationPolicy(.accessory)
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
        let firstLaunch = !FileManager.default.fileExists(atPath: directory.appendingPathComponent("journal.json").path)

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

        setupStatusItem()
        setupPopover()
        createLine()
        createApplicationMenu()

        hotkeys = HotkeyManager { [weak self] shortcut in
            switch shortcut {
            case .popover: self?.togglePopover()
            case .clothesline: self?.toggleLine()
            case .notebook: self?.openDay(self?.model.activeDay ?? Day(Date()))
            }
        }
        hotkeys.register()

        edgeReveal = EdgeRevealController { [weak self] in self?.handleMouseMoved() }
        edgeReveal.start()

        registerObservers()
        timer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }

        if args.contains("--show") || model.preferences.pinned { showLine() }
        if args.contains("--editor") || firstLaunch { openDay(model.today) }
        if args.contains("--review") { openReview() }
        if args.contains("--settings") { openSettings() }
    }

    private func bindModel() {
        model.onOpenDay = { [weak self] day in self?.openDay(day) }
        model.onReturnToWeek = { [weak self] day in self?.returnToWeek(from: day) }
        model.onOpenReview = { [weak self] day in self?.openReview(day: day) }
        model.onOpenSettings = { [weak self] in self?.openSettings() }
        model.onError = { [weak self] message in self?.presentError(message) }
        model.onReminderChanged = { [weak self] in self?.updateStatus() }

        var lineWasEnabled = model.preferences.lineEnabled
        var lastLanguage = model.preferences.language
        model.onPreferencesChanged = { [weak self] in
            guard let self else { return }
            if !model.preferences.reminders { model.reminderPending = false }
            edgeReveal?.cancelEdgeReveal()
            if model.preferences.pinned { edgeReveal?.cancelHide() }
            if !model.preferences.lineEnabled { focus.disableLine(); hideLine() }
            else if !lineWasEnabled {
                if focus.isActive { focus.enableLine() } else { showLine() }
            }
            let needsMenuRebuild = lineWasEnabled != model.preferences.lineEnabled || lastLanguage != model.preferences.language
            lineWasEnabled = model.preferences.lineEnabled
            lastLanguage = model.preferences.language
            updateStatus()
            if needsMenuRebuild {
                createApplicationMenu()
                settings?.title = model.l("settings")
            }
        }
    }

    private func registerObservers() {
        let appCenter = NotificationCenter.default
        appCenter.addObserver(self, selector: #selector(menuDidBeginTracking), name: NSMenu.didBeginTrackingNotification, object: nil)
        appCenter.addObserver(self, selector: #selector(menuDidEndTracking), name: NSMenu.didEndTrackingNotification, object: nil)
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(self, selector: #selector(resume), name: NSWorkspace.didWakeNotification, object: nil)
        center.addObserver(self, selector: #selector(resume), name: NSWorkspace.sessionDidBecomeActiveNotification, object: nil)
        center.addObserver(self, selector: #selector(suspend), name: NSWorkspace.willSleepNotification, object: nil)
        center.addObserver(self, selector: #selector(suspend), name: NSWorkspace.sessionDidResignActiveNotification, object: nil)
    }

    // MARK: - Status Item & Menu Bar Popover

    private func setupStatusItem() {
        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        status.button?.target = self
        status.button?.action = #selector(statusClicked)
        status.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        updateStatus()
    }

    private func setupPopover() {
        popover = NSPopover()
        popover.behavior = .transient
        popover.animates = !model.reduceMotion
        popover.delegate = self
        let controller = NSHostingController(
            rootView: MenuBarNotebookView(
                close: { [weak self] in self?.popover.performClose(nil) },
                openNotebook: { [weak self] day in
                    self?.popover.performClose(nil)
                    self?.openDay(day)
                },
                openClothesline: { [weak self] in
                    self?.popover.performClose(nil)
                    self?.showLineExplicitly()
                },
                openSettings: { [weak self] in
                    self?.popover.performClose(nil)
                    self?.openSettings()
                }
            ).environmentObject(model)
        )
        popover.contentViewController = controller
        popover.contentSize = NSSize(width: 392, height: 460)
    }

    func updateStatus() {
        guard let status else { return }
        status.button?.image = NSImage(
            systemSymbolName: model.reminderPending ? "note.text.badge.plus" : "note.text",
            accessibilityDescription: "AetherNote"
        )
        status.button?.toolTip = model.reminderPending ? model.l("reminderPrompt") : "AetherNote · ⌃⌥N"
    }

    @objc func statusClicked() {
        if NSApp.currentEvent?.type == .rightMouseUp {
            let menu = NSMenu()
            menu.addItem(withTitle: model.l("quickCaptureMenu"), action: #selector(togglePopover), keyEquivalent: "").target = self
            menu.addItem(withTitle: model.l("openWorkspace"), action: #selector(openNotebookAction), keyEquivalent: "").target = self
            if model.preferences.lineEnabled {
                menu.addItem(withTitle: model.l(line.isVisible ? "hide" : "show"), action: #selector(toggleLine), keyEquivalent: "").target = self
            }
            menu.addItem(.separator())
            menu.addItem(withTitle: model.l("review"), action: #selector(openReview), keyEquivalent: "").target = self
            menu.addItem(withTitle: model.l("tidy"), action: #selector(tidyLine), keyEquivalent: "").target = self
            menu.addItem(withTitle: model.l(model.preferences.lineEnabled ? "disableLine" : "lineEnabled"), action: #selector(toggleLineEnabled), keyEquivalent: "").target = self
            menu.addItem(.separator())
            menu.addItem(withTitle: model.l("settings"), action: #selector(openSettings), keyEquivalent: "").target = self
            menu.addItem(withTitle: model.l("checkUpdates"), action: #selector(checkForUpdates), keyEquivalent: "").target = self
            if model.reminderPending {
                menu.addItem(withTitle: model.l("dismiss"), action: #selector(dismissReminder), keyEquivalent: "").target = self
            }
            menu.addItem(.separator())
            menu.addItem(withTitle: model.l("quit"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
            status.menu = menu
            status.button?.performClick(nil)
            status.menu = nil
        } else {
            togglePopover()
        }
    }

    @objc func togglePopover() {
        if popover.isShown {
            popover.performClose(nil)
            return
        }
        guard let button = status.button else { openDay(model.today); return }
        model.refreshClock()
        model.dismissReminder()
        model.flushDrafts()
        model.selectDay(model.today, switchToDayMode: true)
        popover.animates = !model.reduceMotion
        hideLine()
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }

    func popoverDidClose(_ notification: Notification) {
        model.flushDrafts()
    }

    // MARK: - Application Menu

    func createApplicationMenu() {
        let menu = NSMenu(), application = NSMenuItem(), submenu = NSMenu()
        submenu.addItem(withTitle: model.l("quickCaptureMenu"), action: #selector(togglePopover), keyEquivalent: "").target = self
        submenu.addItem(withTitle: model.l("openWorkspace"), action: #selector(openNotebookAction), keyEquivalent: "").target = self
        if model.preferences.lineEnabled {
            submenu.addItem(withTitle: model.l(line?.isVisible == true ? "hide" : "show"), action: #selector(toggleLine), keyEquivalent: "").target = self
        }
        submenu.addItem(withTitle: model.l("review"), action: #selector(openReview), keyEquivalent: "").target = self
        submenu.addItem(withTitle: model.l("tidy"), action: #selector(tidyLine), keyEquivalent: "").target = self
        submenu.addItem(withTitle: model.l(model.preferences.lineEnabled ? "disableLine" : "lineEnabled"), action: #selector(toggleLineEnabled), keyEquivalent: "").target = self
        submenu.addItem(.separator())
        submenu.addItem(withTitle: model.l("settings"), action: #selector(openSettings), keyEquivalent: ",").target = self
        submenu.addItem(withTitle: model.l("checkUpdates"), action: #selector(checkForUpdates), keyEquivalent: "").target = self
        submenu.addItem(withTitle: model.l("close"), action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        submenu.addItem(.separator())
        submenu.addItem(withTitle: model.l("quit"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        application.submenu = submenu
        menu.addItem(application)

        let edit = NSMenuItem(title: model.l("editMenu"), action: nil, keyEquivalent: "")
        let editMenu = NSMenu(title: model.l("editMenu"))
        for (name, action, key) in [
            ("undo", Selector(("undo:")), "z"),
            ("cut", #selector(NSText.cut(_:)), "x"),
            ("copyMenu", #selector(NSText.copy(_:)), "c"),
            ("paste", #selector(NSText.paste(_:)), "v"),
            ("selectAll", #selector(NSText.selectAll(_:)), "a")
        ] {
            editMenu.addItem(withTitle: model.l(name), action: action, keyEquivalent: key)
        }
        edit.submenu = editMenu
        menu.addItem(edit)
        NSApp.mainMenu = menu
    }

    // MARK: - Clothesline Panel

    private func createLine() {
        line = FloatingPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        line.isFloatingPanel = true
        line.level = .floating
        line.isOpaque = false
        line.backgroundColor = .clear
        line.hasShadow = false
        line.hidesOnDeactivate = false
        line.acceptsMouseMovedEvents = true
        line.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        line.contentView = NSHostingView(
            rootView: LineView(
                openDay: { [weak self] in self?.openDay($0) },
                quickCapture: { [weak self] in self?.togglePopover() },
                openNotebook: { [weak self] in self?.openNotebookAction() },
                settings: { [weak self] in self?.openSettings() },
                hide: { [weak self] in self?.hideLine() }
            ).environmentObject(model)
        )
    }

    func showLine() {
        guard model.preferences.lineEnabled, !focus.isActive else { return }
        edgeReveal?.cancelAll()
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) }) ?? NSScreen.main ?? NSScreen.screens.first else { return }
        let width = min(1160, screen.visibleFrame.width - 32)
        line.setFrame(NSRect(x: screen.visibleFrame.midX - width / 2, y: screen.visibleFrame.maxY - 348, width: width, height: 348), display: true)
        line.alphaValue = model.reduceMotion ? 1 : 0
        line.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = model.reduceMotion ? 0 : 0.22
            line.animator().alphaValue = 1
        }
    }

    func showLineExplicitly(syncWeekTo day: Day? = nil) {
        guard model.preferences.lineEnabled else {
            if let day { model.week = day.week().first! }
            openSettings()
            return
        }
        if notebook?.isVisible == true || notebook?.isMiniaturized == true {
            guard canLeaveEditor() else { return }
        }
        if popover.isShown { popover.performClose(nil) }
        if let day { model.week = day.week().first! }
        returningToLine = true
        for window in [notebook, settings].compactMap({ $0 }) where window.isVisible || window.isMiniaturized {
            window.close()
        }
        focus.returnToLine()
        returningToLine = false
        showLine()
    }

    func returnToWeek(from day: Day) {
        if model.preferences.lineEnabled {
            showLineExplicitly(syncWeekTo: day)
        } else {
            guard canLeaveEditor() else { return }
            model.week = day.week().first!
            model.sheetMode = .week
        }
    }

    func hideLine() {
        edgeReveal?.markHidden()
        line?.orderOut(nil)
    }

    @objc func toggleLine() {
        guard model.preferences.lineEnabled else { openNotebookAction(); return }
        if line.isVisible { hideLine() }
        else if focus.isActive { showLineExplicitly() }
        else { showLine() }
    }

    @objc func toggleLineEnabled() { model.preferences.lineEnabled.toggle() }
    @objc func tidyLine() { model.tidy() }
    @objc func dismissReminder() { model.dismissReminder() }
    @objc func menuDidBeginTracking() { edgeReveal?.menuTracking = true; edgeReveal?.cancelHide() }
    @objc func menuDidEndTracking() { edgeReveal?.menuTracking = false }

    private func handleMouseMoved() {
        guard let model, let line else { return }
        edgeReveal.evaluate(
            sessionActive: sessionActive,
            focusActive: focus.isActive,
            lineEnabled: model.preferences.lineEnabled,
            edgeReveal: model.preferences.edgeReveal,
            pinned: model.preferences.pinned,
            isDragging: model.isDraggingLine,
            lineVisible: line.isVisible,
            lineFrame: line.frame,
            showLine: { [weak self] in self?.showLine() },
            hideLine: { [weak self] in self?.hideLine() }
        )
    }

    // MARK: - Notebook & Settings Windows

    @objc func openNotebookAction() { openDay(model.activeDay) }

    func openDay(_ day: Day) {
        let open = notebook?.isVisible == true || notebook?.isMiniaturized == true
        if open && day != model.activeDay {
            guard canLeaveEditor() else { return }
        }
        if popover.isShown { popover.performClose(nil) }
        model.refreshClock()
        model.dismissReminder()
        model.flushDrafts()
        model.selectDay(day, switchToDayMode: true)
        presentNotebook()
    }

    @objc func openReview() { openReview(day: nil) }

    func openReview(day: Day? = nil) {
        if let day {
            model.week = day.week().first!
            model.activeDay = day
        }
        if popover.isShown { popover.performClose(nil) }
        model.sheetMode = .week
        presentNotebook()
    }

    private func presentNotebook() {
        beginFocus(.editor)
        if let notebook {
            present(notebook)
        } else {
            let window = makeWindow(
                title: "AetherNote",
                size: NSSize(width: 580, height: 640),
                minSize: NSSize(width: 520, height: 520),
                root: NotebookWindowView(
                    close: { [weak self] in self?.notebook?.performClose(nil) },
                    showLine: { [weak self] current in self?.returnToWeek(from: current) },
                    openSettings: { [weak self] in self?.openSettings() },
                    canLeaveDay: { [weak self] in self?.canLeaveEditor() ?? true }
                ).environmentObject(model)
            )
            notebook = window
            present(window)
        }
    }

    @objc func openSettings() {
        if popover.isShown { popover.performClose(nil) }
        beginFocus(.settings)
        if settings == nil {
            settings = makeWindow(
                title: model.l("settings"),
                size: NSSize(width: 680, height: 520),
                minSize: NSSize(width: 640, height: 480),
                root: SettingsView(updates: updates, previewReminder: { [weak self] in
                    guard let self else { return }
                    model.reminderPending = true
                    updateStatus()
                    model.showToast(model.l("reminderPrompt"))
                }).environmentObject(model)
            )
        }
        present(settings!)
    }

    @objc func checkForUpdates() { updates.check() }

    // MARK: - Window Helpers & Lifecycle

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        if menuItem.action == #selector(toggleLine) {
            menuItem.title = model.l(line?.isVisible == true ? "hide" : "show")
        }
        return menuItem.action == #selector(checkForUpdates) ? updates.canCheck : true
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
            if let notebook { present(notebook) }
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
        window.isOpaque = false
        window.backgroundColor = .clear
        window.contentView = NSHostingView(rootView: root)
        window.minSize = minSize
        window.center()
        return window
    }

    private func beginFocus(_ window: ClotheslineFocus.Window) {
        focus.begin(window, lineVisible: line.isVisible)
        hideLine()
    }

    private func present(_ window: NSWindow) {
        if window.isMiniaturized { window.deminiaturize(nil) }
        let animate = !window.isVisible && !model.reduceMotion
        window.alphaValue = animate ? 0 : 1
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        if animate {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.16
                window.animator().alphaValue = 1
            }
        }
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
            if let notebook { present(notebook) }
            return false
        }
        return model.flushDrafts()
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        sender === notebook ? canLeaveEditor() : true
    }

    private func focusKind(for window: NSWindow) -> ClotheslineFocus.Window? {
        if window === notebook { return .editor }
        if window === settings { return .settings }
        return nil
    }

    func windowWillMiniaturize(_ notification: Notification) {
        guard let window = notification.object as? NSWindow, let kind = focusKind(for: window) else { return }
        focus.minimize(kind)
    }

    func windowDidDeminiaturize(_ notification: Notification) {
        guard let window = notification.object as? NSWindow, let kind = focusKind(for: window) else { return }
        beginFocus(kind)
    }

    func windowWillClose(_ notification: Notification) {
        model.flushDrafts()
        guard !returningToLine, let window = notification.object as? NSWindow, let kind = focusKind(for: window) else { return }
        let restore = focus.end(kind, lineEnabled: model.preferences.lineEnabled, appActive: NSApp.isActive, sessionActive: sessionActive)
        if restore {
            DispatchQueue.main.async { [weak self] in
                guard let self, NSApp.isActive, sessionActive, !updateRestartRequested else { return }
                showLine()
            }
        }
    }

    func tick() {
        let typing = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown) < 60
        let editingNow = (notebook?.isKeyWindow == true) || popover.isShown
        model.tick(sessionActive: sessionActive, editing: editingNow, recentlyTyping: typing)
    }

    @objc func resume() { sessionActive = true; model.reminder.resumed(at: Date()); tick() }
    @objc func suspend() { sessionActive = false; model.flushDrafts(); hideLine() }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if focus.isActive, let window = [notebook, settings].compactMap({ $0 }).first(where: { $0.isVisible || $0.isMiniaturized }) {
            present(window)
        } else {
            openDay(model.activeDay)
        }
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        edgeReveal?.stop()
        hotkeys?.unregister()
        model?.flushDrafts()
        timer?.invalidate()
        NotificationCenter.default.removeObserver(self)
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        if journalLock >= 0 { flock(journalLock, LOCK_UN); Darwin.close(journalLock) }
    }
}
