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
    func chooseImageFiles() -> [URL] { [] }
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
        ? NSColor(red: 0.06, green: 0.06, blue: 0.08, alpha: 1)
        : NSColor.white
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

@Test @MainActor func modelRichCaptureTasksTagsMoodsAndUndoFlows() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: dir) }
    let now = Calendar.journal.date(from: DateComponents(year: 2026, month: 12, day: 26, hour: 11, minute: 45))!
    let mockDialogs = MockDialogService()
    let model = try AppModel(directory: dir, clock: { now }, dialogs: mockDialogs)

    #expect(model.append("重构 AetherNote 1.0 #工作", day: model.today, isStarred: true))
    #expect(model.append("- [ ] 准备发布说明 #工作", day: model.today))
    model.setMood(.great, day: model.today)
    #expect(model.journal.mood(on: model.today) == .great)
    #expect(model.stats.openTasks == 1 && model.stats.starredCount == 1)

    let taskEntry = model.journal.records(on: model.today)[1]
    model.toggleTaskCompleted(taskEntry, day: model.today)
    #expect(model.stats.completedTasks == 1 && model.stats.openTasks == 0)

    // Delete + instant Undo restores exact entry and order
    model.remove(taskEntry, day: model.today, allowUndo: true)
    #expect(model.journal.records(on: model.today).count == 1)
    #expect(model.undoDelete())
    #expect(model.journal.records(on: model.today).count == 2)

    // Local image attachment round-trip + photo-only entry + photosOnly filter
    let sampleImg = NSImage(size: NSSize(width: 120, height: 80), flipped: false) { rect in
        NSColor(calibratedRed: 0.22, green: 0.51, blue: 0.98, alpha: 1).setFill()
        rect.fill()
        return true
    }
    let savedFile = try #require(model.importImage(sampleImg))
    #expect(model.attachments.image(for: savedFile) != nil)
    #expect(model.append("附带一张本地截图 #设计", day: model.today, attachments: [savedFile]))
    #expect(model.stats.photoCount == 1)
    #expect(model.journal.timeline(photosOnly: true).count == 1)

    // Export Markdown via injected dialog
    let exportURL = dir.appendingPathComponent("day.md")
    mockDialogs.saveURL = exportURL
    model.exportDay(model.today)
    let md = try String(contentsOf: exportURL, encoding: .utf8)
    #expect(md.contains("- [x]") && md.contains("★"))
}

@Test @MainActor func v100ViewsRenderCleanlyAcrossLanguagesAndThemes() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: dir) }
    let now = Calendar.journal.date(from: DateComponents(year: 2026, month: 12, day: 26, hour: 11, minute: 45))!
    let model = try AppModel(directory: dir, clock: { now })
    let updates = AppUpdates()
    let previewDir = ProcessInfo.processInfo.environment["AETHERNOTE_PREVIEW_DIR"]
    if let previewDir {
        try FileManager.default.createDirectory(atPath: previewDir, withIntermediateDirectories: true)
    }

    let d0 = model.today.adding(days: -7)
    let dYear = model.today.adding(months: -12)
    let d1 = model.today.adding(days: -2)
    let d2 = model.today.adding(days: -1)
    model.setMood(.reflective, day: dYear)
    #expect(model.append("去年今天写下的年度回顾，现在翻看依然很有触动 #回忆", day: dYear, isStarred: true))
    model.setMood(.calm, day: d0)
    #expect(model.append("上周整理了一周计划 #工作", day: d0))
    model.setMood(.calm, day: d1)
    #expect(model.append("梳理年底计划，整理个人效率工作流 #思考", day: d1, isStarred: true))
    #expect(model.append("- [x] 跑完 5 公里 #生活", day: d1))
    model.setMood(.happy, day: d2)
    #expect(model.append("和朋友喝了手冲咖啡，讨论新产品设计 #生活", day: d2))
    #expect(model.append("- [x] 完成核心架构拆解 #工作", day: d2))
    model.setMood(.great, day: model.today)
    let samplePhoto = NSImage(size: NSSize(width: 320, height: 220), flipped: false) { rect in
        let grad = NSGradient(colors: [
            NSColor(calibratedRed: 0.16, green: 0.45, blue: 0.88, alpha: 1),
            NSColor(calibratedRed: 0.34, green: 0.76, blue: 0.82, alpha: 1)
        ])!
        grad.draw(in: rect, angle: 45)
        return true
    }
    let samplePhotoFile = model.importImage(samplePhoto)
    #expect(model.append("正式发布 **AetherNote 1.2**：全新原生 Mac 日记本，支持本地照片与截图粘贴 #工作 #里程碑", day: model.today, isStarred: true, attachments: samplePhotoFile.map { [$0] } ?? []))
    #expect(model.append("支持 `#标签`、每日心情、星标高亮与 Markdown 行内排版 #工作", day: model.today))
    #expect(model.append("- [x] 完成 Apple 公证与自动化测试 #工作", day: model.today))
    #expect(model.append("- [ ] 晚上整理本周收获并提前准备 v1.1 日历热力图 #生活", day: model.today))

    for language in [Language.zh, .en, .ja] {
        model.preferences.language = language
        let configs: [(MaterialStyle, AppearanceMode, NSAppearance.Name, String)] = [
            (.glass, .light, .aqua, "light"),
            (.glass, .dark, .darkAqua, "dark"),
            (.paper, .light, .aqua, "paper")
        ]
        for (material, mode, nsApp, label) in configs {
            model.preferences.material = material
            model.preferences.appearance = mode
            let save = previewDir != nil && (language == .zh || label == "light")
            let tag = "\(language.rawValue)-\(label)"

            model.section = .day
            try renderPreview(
                MainStudioView().environmentObject(model),
                size: NSSize(width: 960, height: 660),
                appearance: nsApp,
                outputPath: save ? "\(previewDir!)/v100-day-\(tag).png" : nil
            )

            model.section = .timeline
            try renderPreview(
                MainStudioView().environmentObject(model),
                size: NSSize(width: 960, height: 660),
                appearance: nsApp,
                outputPath: (save && language == .zh && label == "light") ? "\(previewDir!)/v100-timeline-\(tag).png" : nil
            )

            model.section = .calendar
            try renderPreview(
                MainStudioView().environmentObject(model),
                size: NSSize(width: 960, height: 760),
                appearance: nsApp,
                outputPath: (save && language == .zh && (label == "light" || label == "dark")) ? "\(previewDir!)/v120-calendar-\(tag).png" : nil
            )

            model.section = .photos
            try renderPreview(
                MainStudioView().environmentObject(model),
                size: NSSize(width: 960, height: 660),
                appearance: nsApp,
                outputPath: (save && language == .zh && label == "light") ? "\(previewDir!)/v120-photos-\(tag).png" : nil
            )

            model.section = .tasks
            try renderPreview(
                MainStudioView().environmentObject(model),
                size: NSSize(width: 960, height: 660),
                appearance: nsApp,
                outputPath: (save && language == .zh && label == "light") ? "\(previewDir!)/v100-tasks-\(tag).png" : nil
            )

            try renderPreview(
                QuickCapturePopoverView().environmentObject(model),
                size: NSSize(width: 392, height: 420),
                appearance: nsApp,
                outputPath: (save && language == .zh) ? "\(previewDir!)/v100-popover-\(tag).png" : nil
            )

            try renderPreview(
                SettingsView(updates: updates, previewReminder: {}).environmentObject(model),
                size: NSSize(width: 680, height: 540),
                appearance: nsApp,
                outputPath: (save && language == .zh && label == "light") ? "\(previewDir!)/v100-settings-\(tag).png" : nil
            )
        }
    }
}
