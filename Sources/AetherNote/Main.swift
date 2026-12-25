import AppKit
import SwiftUI
import Carbon
import AetherNoteCore

final class FloatingPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

final class CapturePanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuItemValidation {
    var model: AppModel!
    var status: NSStatusItem!
    var line: FloatingPanel!
    var capture: CapturePanel?
    var workspace: NSWindow?
    var settings: NSWindow?
    var focus = ClotheslineFocus()
    var returningToLine = false
    var menuTracking = false
    var timer: Timer?
    var mouseMonitor: Any?
    var localMonitor: Any?
    var hotKeys: [EventHotKeyRef] = []
    var hotKeyHandler: EventHandlerRef?
    var sessionActive = true
    var lastEdge = Date.distantPast
    var hideWork: DispatchWorkItem?
    var edgeWork: DispatchWorkItem?
    var journalLock: Int32 = -1
    var updates: AppUpdates!
    var customDataDirectory: String?
    var updateRestartRequested = false

    private var relaunchFile: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("AetherNote/update-relaunch.json")
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        let args = ProcessInfo.processInfo.arguments
        let resumedDirectory: String?
        do { resumedDirectory = try UpdateRelaunch.consume(from: relaunchFile, applicationPath: Bundle.main.bundleURL.path, now: Date()) }
        catch {
            let alert = NSAlert(); alert.messageText = "AetherNote"; alert.informativeText = error.localizedDescription
            alert.runModal(); NSApp.terminate(nil); return
        }
        let explicitDirectory = args.firstIndex(of: "--data-dir").flatMap { args.indices.contains($0 + 1) ? args[$0 + 1] : nil } ?? resumedDirectory
        customDataDirectory = explicitDirectory.map { URL(fileURLWithPath: $0, isDirectory: true).standardizedFileURL.path }
        let directory = explicitDirectory.map { URL(fileURLWithPath: $0, isDirectory: true) }
            ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("AetherNote", isDirectory: true)
        let firstLaunch = !FileManager.default.fileExists(atPath: directory.appendingPathComponent("journal.json").path)
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            journalLock = Darwin.open(directory.appendingPathComponent(".writer.lock").path, O_CREAT | O_RDWR, 0o600)
            guard journalLock >= 0, flock(journalLock, LOCK_EX | LOCK_NB) == 0 else {
                NSRunningApplication.runningApplications(withBundleIdentifier: "com.aethernative.AetherNote").first { $0.processIdentifier != ProcessInfo.processInfo.processIdentifier }?.activate(options: [])
                NSApp.terminate(nil); return
            }
            if args.contains("--demo"), explicitDirectory != nil { try seedDemo(directory) }
            model = try AppModel(directory: directory)
        } catch {
            let alert = NSAlert(); alert.messageText = "AetherNote"; alert.informativeText = error.localizedDescription + "\n" + directory.path
            alert.addButton(withTitle: "OK"); alert.runModal(); NSApp.terminate(nil); return
        }

        model.onOpenDay = { [weak self] day in self?.openDay(day) }
        model.onReturnToWeek = { [weak self] day in self?.returnToWeek(from: day) }
        model.onOpenReview = { [weak self] day in self?.openReview(day: day) }
        model.onOpenSettings = { [weak self] in self?.openSettings() }
        model.onOpenCapture = { [weak self] in self?.openQuickCapture() }
        model.onError = { [weak self] message in self?.presentError(message) }

        var lineWasEnabled = model.preferences.lineEnabled
        var lastLanguage = model.preferences.language
        model.onPreferencesChanged = { [weak self] in
            guard let self else { return }
            if !model.preferences.reminders { model.reminderPending = false }
            cancelEdgeReveal()
            if model.preferences.pinned { hideWork?.cancel(); hideWork = nil }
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
                workspace?.title = "AetherNote"
                settings?.title = model.l("settings")
            }
        }
        model.onReminderChanged = { [weak self] in self?.updateStatus() }

        updates = AppUpdates()
        updates.willRestart = { [weak self] in self?.updateRestartRequested = true }

        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        status.button?.target = self; status.button?.action = #selector(statusClicked)
        status.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        updateStatus()

        createLine(); registerShortcuts(); createApplicationMenu()

        mouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved]) { [weak self] _ in self?.mouseMoved() }
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved]) { [weak self] event in self?.mouseMoved(); return event }

        let appCenter = NotificationCenter.default
        appCenter.addObserver(self, selector: #selector(menuDidBeginTracking), name: NSMenu.didBeginTrackingNotification, object: nil)
        appCenter.addObserver(self, selector: #selector(menuDidEndTracking), name: NSMenu.didEndTrackingNotification, object: nil)

        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(self, selector: #selector(resume), name: NSWorkspace.didWakeNotification, object: nil)
        center.addObserver(self, selector: #selector(resume), name: NSWorkspace.sessionDidBecomeActiveNotification, object: nil)
        center.addObserver(self, selector: #selector(suspend), name: NSWorkspace.willSleepNotification, object: nil)
        center.addObserver(self, selector: #selector(suspend), name: NSWorkspace.sessionDidResignActiveNotification, object: nil)

        timer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }

        if firstLaunch || args.contains("--show") || model.preferences.pinned { showLine() }
        if args.contains("--capture") { openQuickCapture() }
        if args.contains("--editor") { openDay(model.today) }
        if args.contains("--review") { openReview() }
        if args.contains("--settings") { openSettings() }
    }

    func createApplicationMenu() {
        let menu = NSMenu(), application = NSMenuItem(), submenu = NSMenu()
        submenu.addItem(withTitle: model.l("quickCaptureMenu"), action: #selector(quickAdd), keyEquivalent: "").target = self
        submenu.addItem(withTitle: model.l("openWorkspace"), action: #selector(openWorkspaceAction), keyEquivalent: "").target = self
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
        application.submenu = submenu; menu.addItem(application)

        let edit = NSMenuItem(title: model.l("editMenu"), action: nil, keyEquivalent: ""), editMenu = NSMenu(title: model.l("editMenu"))
        for (name, action, key) in [
            ("undo", Selector(("undo:")), "z"),
            ("cut", #selector(NSText.cut(_:)), "x"),
            ("copyMenu", #selector(NSText.copy(_:)), "c"),
            ("paste", #selector(NSText.paste(_:)), "v"),
            ("selectAll", #selector(NSText.selectAll(_:)), "a")
        ] {
            editMenu.addItem(withTitle: model.l(name), action: action, keyEquivalent: key)
        }
        edit.submenu = editMenu; menu.addItem(edit); NSApp.mainMenu = menu
    }

    func createLine() {
        line = FloatingPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        line.isFloatingPanel = true; line.level = .floating; line.isOpaque = false; line.backgroundColor = .clear
        line.hasShadow = false; line.hidesOnDeactivate = false; line.acceptsMouseMovedEvents = true
        line.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        line.contentView = NSHostingView(
            rootView: LineView(
                openDay: { [weak self] in self?.openDay($0) },
                quickCapture: { [weak self] in self?.openQuickCapture() },
                review: { [weak self] in self?.openWorkspaceAction() },
                settings: { [weak self] in self?.openSettings() },
                hide: { [weak self] in self?.hideLine() }
            ).environmentObject(model)
        )
    }

    func showLine() {
        guard model.preferences.lineEnabled, !focus.isActive else { return }
        cancelEdgeReveal()
        hideWork?.cancel(); hideWork = nil
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) }) ?? NSScreen.main ?? NSScreen.screens.first else { return }
        let width = min(1180, screen.visibleFrame.width - 32)
        line.setFrame(NSRect(x: screen.visibleFrame.midX - width / 2, y: screen.visibleFrame.maxY - 356, width: width, height: 356), display: true)
        line.alphaValue = model.reduceMotion ? 1 : 0
        line.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { context in context.duration = model.reduceMotion ? 0 : 0.22; line.animator().alphaValue = 1 }
    }

    func showLineExplicitly(syncWeekTo day: Day? = nil) {
        guard model.preferences.lineEnabled else {
            if let day { model.week = day.week().first! }
            openSettings()
            return
        }
        if workspace?.isVisible == true || workspace?.isMiniaturized == true {
            guard canLeaveEditor() else { return }
        }
        if let day { model.week = day.week().first! }
        returningToLine = true
        for window in [capture, workspace, settings].compactMap({ $0 }) where window.isVisible || window.isMiniaturized {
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
            model.workspaceMode = .week
        }
    }

    func cancelEdgeReveal() { edgeWork?.cancel(); edgeWork = nil }

    func hideLine() {
        cancelEdgeReveal(); hideWork?.cancel(); hideWork = nil
        lastEdge = Date(); line.orderOut(nil)
    }

    @objc func toggleLine() {
        guard model.preferences.lineEnabled else { openWorkspaceAction(); return }
        if line.isVisible {
            hideLine()
        } else if focus.isActive {
            showLineExplicitly()
        } else {
            showLine()
        }
    }

    @objc func toggleLineEnabled() { model.preferences.lineEnabled.toggle() }
    @objc func tidyLine() { model.tidy() }
    @objc func menuDidBeginTracking() { menuTracking = true; hideWork?.cancel(); hideWork = nil }
    @objc func menuDidEndTracking() { menuTracking = false }

    private func isAtRevealEdge(_ point: NSPoint) -> Bool {
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(point, $0.frame, false) }) else { return false }
        return point.y >= screen.frame.maxY - 2 && abs(point.x - screen.frame.midX) < 180
    }

    func mouseMoved() {
        guard let model, let line, sessionActive, !focus.isActive else { cancelEdgeReveal(); return }
        let point = NSEvent.mouseLocation
        if model.preferences.lineEnabled && model.preferences.edgeReveal && !line.isVisible,
           isAtRevealEdge(point), Date().timeIntervalSince(lastEdge) > 1.5 {
            if edgeWork == nil {
                let work = DispatchWorkItem { [weak self] in
                    guard let self else { return }
                    edgeWork = nil
                    guard sessionActive, !focus.isActive, model.preferences.lineEnabled, model.preferences.edgeReveal,
                          !line.isVisible, isAtRevealEdge(NSEvent.mouseLocation) else { return }
                    lastEdge = Date(); showLine()
                }
                edgeWork = work
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6, execute: work)
            }
        } else { cancelEdgeReveal() }
        if line.isVisible && !model.preferences.pinned {
            if menuTracking || model.isDraggingLine || line.frame.insetBy(dx: -10, dy: -15).contains(point) {
                hideWork?.cancel(); hideWork = nil
            } else if hideWork == nil {
                let work = DispatchWorkItem { [weak self] in self?.hideLine() }
                hideWork = work; DispatchQueue.main.asyncAfter(deadline: .now() + 1.5, execute: work)
            }
        }
    }

    func updateStatus() {
        guard let status else { return }
        status.button?.image = NSImage(systemSymbolName: model.reminderPending ? "note.text.badge.plus" : "note.text", accessibilityDescription: "AetherNote")
        status.button?.toolTip = model.reminderPending ? model.l("reminderPrompt") : "AetherNote · ⌃⌥N"
    }

    @objc func statusClicked() {
        if NSApp.currentEvent?.type == .rightMouseUp {
            let menu = NSMenu()
            menu.addItem(withTitle: model.l("quickCaptureMenu"), action: #selector(quickAdd), keyEquivalent: "").target = self
            menu.addItem(withTitle: model.l("openWorkspace"), action: #selector(openWorkspaceAction), keyEquivalent: "").target = self
            if model.preferences.lineEnabled {
                menu.addItem(withTitle: model.l(line.isVisible ? "hide" : "show"), action: #selector(toggleLine), keyEquivalent: "").target = self
            }
            menu.addItem(.separator())
            menu.addItem(withTitle: model.l("review"), action: #selector(openReview), keyEquivalent: "").target = self
            menu.addItem(withTitle: model.l("tidy"), action: #selector(tidyLine), keyEquivalent: "").target = self
            menu.addItem(withTitle: model.l(model.preferences.lineEnabled ? "disableLine" : "lineEnabled"), action: #selector(toggleLineEnabled), keyEquivalent: "").target = self
            menu.addItem(.separator())
            for (key, action) in [("settings", #selector(openSettings)), ("checkUpdates", #selector(checkForUpdates))] {
                menu.addItem(withTitle: model.l(key), action: action, keyEquivalent: "").target = self
            }
            if model.reminderPending {
                menu.addItem(withTitle: model.l("dismiss"), action: #selector(dismissReminder), keyEquivalent: "").target = self
            }
            menu.addItem(.separator())
            menu.addItem(withTitle: model.l("quit"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
            status.menu = menu; status.button?.performClick(nil); status.menu = nil
        } else if model.reminderPending || !model.preferences.lineEnabled {
            openQuickCapture()
        } else {
            toggleLine()
        }
    }

    @objc func quickAdd() { openQuickCapture() }
    @objc func dismissReminder() { model.dismissReminder() }

    func openQuickCapture() {
        model.refreshClock(); model.dismissReminder(); model.flushDrafts()
        model.captureSession += 1
        beginFocus(.capture)
        if let capture {
            positionCapturePanel(capture)
            present(capture)
        } else {
            let panel = CapturePanel(
                contentRect: NSRect(x: 0, y: 0, width: 540, height: 260),
                styleMask: [.borderless, .fullSizeContentView],
                backing: .buffered,
                defer: false
            )
            panel.isFloatingPanel = true
            panel.level = .floating
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = true
            panel.isMovableByWindowBackground = true
            panel.isReleasedWhenClosed = false
            panel.delegate = self
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            let hosting = NSHostingView(
                rootView: QuickCaptureView(
                    close: { [weak self] in self?.capture?.close() },
                    openWorkspace: { [weak self] day in
                        self?.capture?.close()
                        self?.openDay(day)
                    }
                ).environmentObject(model)
            )
            hosting.sizingOptions = [.intrinsicContentSize]
            panel.contentView = hosting
            positionCapturePanel(panel)
            capture = panel
            present(panel)
        }
    }

    private func positionCapturePanel(_ panel: NSPanel) {
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) }) ?? NSScreen.main ?? NSScreen.screens.first else { return }
        let fit = panel.contentView?.fittingSize ?? NSSize(width: 540, height: 240)
        let width: CGFloat = 540
        let height = max(180, min(380, fit.height))
        let x = screen.visibleFrame.midX - width / 2
        let y = screen.visibleFrame.maxY - height - 110
        panel.setFrame(NSRect(x: x, y: y, width: width, height: height), display: true)
    }

    @objc func openWorkspaceAction() {
        openDay(model.activeDay)
    }

    func openDay(_ day: Day) {
        let workspaceOpen = workspace?.isVisible == true || workspace?.isMiniaturized == true
        if workspaceOpen && day != model.activeDay {
            guard canLeaveEditor() else { return }
        }
        model.refreshClock(); model.dismissReminder(); model.flushDrafts()
        model.selectDay(day, switchToDayMode: true)
        presentWorkspace()
    }

    @objc func openReview() { openReview(day: nil) }

    func openReview(day: Day? = nil) {
        if let day {
            model.week = day.week().first!
            model.activeDay = day
        }
        model.workspaceMode = .week
        presentWorkspace()
    }

    private func presentWorkspace() {
        beginFocus(.editor)
        if let workspace {
            present(workspace)
        } else {
            let window = makeWindow(
                title: "AetherNote",
                size: NSSize(width: 900, height: 640),
                minSize: NSSize(width: 760, height: 540),
                root: WorkspaceView(
                    close: { [weak self] in self?.workspace?.performClose(nil) },
                    showLine: { [weak self] current in self?.returnToWeek(from: current) },
                    openSettings: { [weak self] in self?.openSettings() },
                    canLeaveDay: { [weak self] in self?.canLeaveEditor() ?? true }
                ).environmentObject(model)
            )
            workspace = window
            present(window)
        }
    }

    @objc func openSettings() {
        beginFocus(.settings)
        if settings == nil {
            settings = makeWindow(
                title: model.l("settings"),
                size: NSSize(width: 700, height: 540),
                minSize: NSSize(width: 640, height: 500),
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
            let alert = NSAlert(); alert.messageText = model.l("unsavedUpdateEdit"); alert.addButton(withTitle: model.l("ok"))
            NSApp.activate(ignoringOtherApps: true); alert.runModal()
            if let workspace { present(workspace) }
            return false
        }
        guard model.flushDrafts() else { return false }
        do {
            if updateRestartRequested, let customDataDirectory {
                try UpdateRelaunch(applicationPath: Bundle.main.bundleURL.path, dataDirectory: customDataDirectory, now: Date()).save(to: relaunchFile)
            }
            return true
        } catch { model.errorMessage = model.l("saveError"); return false }
    }

    func makeWindow<V: View>(title: String, size: NSSize, minSize: NSSize, root: V) -> NSWindow {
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

    func beginFocus(_ window: ClotheslineFocus.Window) {
        focus.begin(window, lineVisible: line.isVisible)
        hideLine()
    }

    func present(_ window: NSWindow) {
        if window.isMiniaturized { window.deminiaturize(nil) }
        let animate = !window.isVisible && !model.reduceMotion
        window.alphaValue = animate ? 0 : 1
        NSApp.activate(ignoringOtherApps: true); window.makeKeyAndOrderFront(nil)
        if animate {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.16; window.animator().alphaValue = 1
            }
        }
    }

    func presentError(_ message: String) {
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
            let alert = NSAlert(); alert.messageText = model.l("unsavedEdit")
            alert.addButton(withTitle: model.l("ok")); alert.runModal()
            if let workspace { present(workspace) }
            return false
        }
        return model.flushDrafts()
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        sender === workspace ? canLeaveEditor() : true
    }

    private func focusKind(for window: NSWindow) -> ClotheslineFocus.Window? {
        if window === workspace { return .editor }
        if window === settings { return .settings }
        if window === capture { return .capture }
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
        let restore = focus.end(kind, lineEnabled: model.preferences.lineEnabled,
                                appActive: NSApp.isActive, sessionActive: sessionActive)
        if restore {
            DispatchQueue.main.async { [weak self] in
                guard let self, NSApp.isActive, sessionActive, !updateRestartRequested else { return }
                showLine()
            }
        }
    }

    func tick() {
        let typing = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown) < 60
        let editingNow = (workspace?.isKeyWindow == true) || (capture?.isKeyWindow == true)
        model.tick(sessionActive: sessionActive, editing: editingNow, recentlyTyping: typing)
    }

    @objc func resume() { sessionActive = true; model.reminder.resumed(at: Date()); tick() }
    @objc func suspend() { sessionActive = false; model.flushDrafts(); hideLine() }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if focus.isActive, let window = [capture, workspace, settings].compactMap({ $0 }).first(where: { $0.isVisible || $0.isMiniaturized }) {
            present(window)
        } else if model.preferences.lineEnabled {
            showLine()
        } else {
            openWorkspaceAction()
        }
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        cancelEdgeReveal(); hideWork?.cancel()
        model?.flushDrafts(); timer?.invalidate()
        NotificationCenter.default.removeObserver(self)
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        if let mouseMonitor { NSEvent.removeMonitor(mouseMonitor) }
        if let localMonitor { NSEvent.removeMonitor(localMonitor) }
        hotKeys.forEach { UnregisterEventHotKey($0) }
        if let hotKeyHandler { RemoveEventHandler(hotKeyHandler) }
        if journalLock >= 0 { flock(journalLock, LOCK_UN); Darwin.close(journalLock) }
    }

    func registerShortcuts() {
        var specification = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let pointer = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
            guard let context, let event else { return OSStatus(eventNotHandledErr) }
            var id = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
            let delegate = Unmanaged<AppDelegate>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated {
                switch id.id {
                case 1: delegate.openQuickCapture()
                case 2: delegate.toggleLine()
                case 3: delegate.openWorkspaceAction()
                default: break
                }
            }
            return noErr
        }, 1, &specification, pointer, &hotKeyHandler)

        for (id, key) in [(UInt32(1), UInt32(kVK_ANSI_N)), (UInt32(2), UInt32(kVK_ANSI_L)), (UInt32(3), UInt32(kVK_ANSI_J))] {
            var ref: EventHotKeyRef?
            if RegisterEventHotKey(key, UInt32(controlKey | optionKey), EventHotKeyID(signature: 0x41454E54, id: id), GetApplicationEventTarget(), 0, &ref) == noErr, let ref {
                hotKeys.append(ref)
            }
        }
    }

    func seedDemo(_ directory: URL) throws {
        let disk = JournalDisk(directory: directory)
        guard !FileManager.default.fileExists(atPath: disk.file.path) else { return }
        var journal = Journal()
        let today = Day(Date()), monday = today.week().first!
        let samples = ["梳理这一周的计划\n散步二十分钟", "完成一个小功能\n和朋友喝了杯咖啡", "把复杂的问题写清楚", "读了几页书\n整理桌面", "做完了第一版\n给自己留一点空白", "去了公园", "好好休息"]
        for i in -7..<1 {
            let day = monday.adding(days: i)
            if day <= today, let date = day.date() { try journal.append(samples[(i + 7) % 7], on: day, now: date) }
        }
        if today != monday { try journal.append("做过的小事，也值得记住。", on: today, now: Date()) }
        try disk.save(journal)
    }
}

@main enum AetherNoteMain {
    @MainActor static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate(); app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}
