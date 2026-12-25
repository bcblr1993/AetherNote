import AppKit
import SwiftUI
import Testing
import UniformTypeIdentifiers
import AetherNoteCore
@testable import AetherNote

@MainActor
private final class MockDialogService: SystemDialogServing {
    var copiedText: String?
    var openedDirectory: URL?
    var saveURL: URL?
    var chosenJSONURL: URL?
    var confirmResult = true

    func copyToPasteboard(_ text: String) { copiedText = text }
    func openDirectory(_ url: URL) { openedDirectory = url }
    func saveFile(defaultName: String, contentType: UTType, write: (URL) throws -> Void) -> Result<Bool, Error> {
        guard let saveURL else { return .success(false) }
        do { try write(saveURL); return .success(true) }
        catch { return .failure(error) }
    }
    func chooseJSONFile() -> URL? { chosenJSONURL }
    func confirmRestore(nonEmptyDays: Int, entryCountText: String, title: String, warning: String, confirmTitle: String, cancelTitle: String) -> Bool {
        confirmResult
    }
}

@MainActor
private func renderPreview<V: View>(
    _ view: V,
    size: NSSize,
    appearance: NSAppearance.Name = .aqua,
    outputPath: String? = nil
) throws {
    let container = NSView(frame: NSRect(origin: .zero, size: size))
    container.wantsLayer = true
    container.layer?.backgroundColor = (appearance == .darkAqua
        ? NSColor(red: 0.08, green: 0.08, blue: 0.10, alpha: 1)
        : NSColor(red: 0.93, green: 0.93, blue: 0.95, alpha: 1)
    ).cgColor
    container.appearance = NSAppearance(named: appearance)

    let host = NSHostingView(rootView: view.frame(width: size.width, height: size.height))
    host.frame = container.bounds
    host.appearance = NSAppearance(named: appearance)
    container.addSubview(host)
    container.layoutSubtreeIfNeeded()
    host.layoutSubtreeIfNeeded()

    #expect(host.fittingSize.width <= size.width + 2)
    let rep = container.bitmapImageRepForCachingDisplay(in: container.bounds)
    #expect(rep != nil)
    if let rep {
        container.cacheDisplay(in: container.bounds, to: rep)
        #expect(rep.pixelsWide > 0 && rep.pixelsHigh > 0)
        if let outputPath, let png = rep.representation(using: .png, properties: [:]) {
            try png.write(to: URL(fileURLWithPath: outputPath))
        }
    }
}

@Test @MainActor func modelMultilineSearchUndoAndDialogInjectionFlows() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: dir) }
    let now = Calendar.journal.date(from: DateComponents(year: 2026, month: 12, day: 25, hour: 12))!
    let mockDialogs = MockDialogService()
    let model = try AppModel(directory: dir, clock: { now }, dialogs: mockDialogs)

    #expect(model.append("first line\nsecond line", day: model.today, splitLines: false))
    #expect(model.journal.records(on: model.today).count == 1)
    #expect(model.journal.records(on: model.today).first?.text == "first line\nsecond line")

    #expect(model.append("alpha\nbeta", day: model.today, splitLines: true))
    #expect(model.journal.records(on: model.today).count == 3)

    // Injectable clipboard + export verification
    model.copy("hello")
    #expect(mockDialogs.copiedText == "hello")
    let mdExportURL = dir.appendingPathComponent("week.md")
    mockDialogs.saveURL = mdExportURL
    model.exportWeek()
    let exportedMD = try String(contentsOf: mdExportURL, encoding: .utf8)
    #expect(exportedMD.contains("alpha") && exportedMD.contains("beta"))

    // Delete + instant Undo restores exact entry and order
    let second = model.journal.records(on: model.today)[1]
    model.remove(second, day: model.today, allowUndo: true)
    #expect(model.journal.records(on: model.today).count == 2)
    #expect(model.pendingUndo?.entry == second)
    #expect(model.undoDelete())
    #expect(model.journal.records(on: model.today).count == 3)
    #expect(model.journal.records(on: model.today)[1] == second)
    #expect(model.pendingUndo == nil)

    let past = model.today.adding(days: -14)
    #expect(model.append("older café memo", day: past, splitLines: false))
    let matches = model.journal.search("cafe")
    #expect(matches.count == 1 && matches.first?.day == past)

    model.jumpTo(date: past.date()!)
    #expect(model.week == past.week().first!)
    model.returnToCurrentWeek()
    #expect(model.week == model.today.week().first!)
}

@Test @MainActor func allViewsLayoutCleanlyAcrossLanguagesMaterialsAndAppearances() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: dir) }
    let now = Calendar.journal.date(from: DateComponents(year: 2026, month: 12, day: 25, hour: 15, minute: 30))!
    let model = try AppModel(directory: dir, clock: { now })
    let updates = AppUpdates()
    let previewDir = ProcessInfo.processInfo.environment["AETHERNOTE_PREVIEW_DIR"]
    if let previewDir {
        try FileManager.default.createDirectory(atPath: previewDir, withIntermediateDirectories: true)
    }

    let monday = model.today.week().first!
    #expect(model.append("梳理这一周的计划\n去公园散步二十分钟", day: monday, splitLines: true))
    #expect(model.append("重画极简 7 点周轨与直接行内书写体验", day: monday.adding(days: 1), splitLines: false))
    #expect(model.append("拆解代码结构，完成模块化架构重构\n补充注入式测试", day: monday.adding(days: 2), splitLines: true))
    #expect(model.append("读完《设计心理学》第四章", day: monday.adding(days: 3), splitLines: false))
    #expect(model.append("完成 AetherNote 0.4.0 全新极简设计\n新增菜单栏原生速记浮窗与 ⌘Z 撤销删除", day: model.today, splitLines: true))

    for language in [Language.zh, .en, .ja] {
        model.preferences.language = language
        for material in [MaterialStyle.paper, .white, .glass] {
            model.preferences.material = material
            let appearances: [NSAppearance.Name] = (material == .glass) ? [.aqua, .darkAqua] : [.aqua]
            for appearance in appearances {
                let modeTag = appearance == .darkAqua ? "dark" : "light"
                let tag = "\(language.rawValue)-\(material.rawValue)-\(modeTag)"
                let saveFull = previewDir != nil && (
                    (language == .zh && (material == .paper || material == .glass))
                    || (language != .zh && material == .paper)
                )

                model.sheetMode = .day
                try renderPreview(
                    NotebookWindowView().environmentObject(model),
                    size: NSSize(width: 580, height: 640),
                    appearance: appearance,
                    outputPath: saveFull ? "\(previewDir!)/notebook-day-\(tag).png" : nil
                )

                model.sheetMode = .week
                try renderPreview(
                    NotebookWindowView().environmentObject(model),
                    size: NSSize(width: 580, height: 640),
                    appearance: appearance,
                    outputPath: saveFull ? "\(previewDir!)/notebook-week-\(tag).png" : nil
                )

                model.sheetMode = .day
                try renderPreview(
                    MenuBarNotebookView().environmentObject(model),
                    size: NSSize(width: 392, height: 460),
                    appearance: appearance,
                    outputPath: saveFull ? "\(previewDir!)/popover-\(tag).png" : nil
                )

                try renderPreview(
                    LineView(openDay: { _ in }, quickCapture: {}, openNotebook: {}, settings: {}, hide: {}).environmentObject(model),
                    size: NSSize(width: 1120, height: 348),
                    appearance: appearance,
                    outputPath: saveFull ? "\(previewDir!)/line-\(tag).png" : nil
                )

                try renderPreview(
                    SettingsView(updates: updates, previewReminder: {}).environmentObject(model),
                    size: NSSize(width: 680, height: 520),
                    appearance: appearance,
                    outputPath: saveFull ? "\(previewDir!)/settings-\(tag).png" : nil
                )
            }
        }
    }
}
