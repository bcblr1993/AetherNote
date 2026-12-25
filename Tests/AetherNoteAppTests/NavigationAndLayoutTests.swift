import AppKit
import SwiftUI
import Testing
import AetherNoteCore
@testable import AetherNote

@MainActor
private func renderPreview<V: View>(_ view: V, size: NSSize, appearance: NSAppearance.Name = .darkAqua, outputPath: String? = nil) throws {
    let container = NSView(frame: NSRect(origin: .zero, size: size))
    container.wantsLayer = true
    container.layer?.backgroundColor = (appearance == .darkAqua ? NSColor(white: 0.14, alpha: 1) : NSColor(white: 0.94, alpha: 1)).cgColor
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

@Test @MainActor func modelMultilineSearchUndoAndDateJumpFlows() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: dir) }
    let now = Calendar.journal.date(from: DateComponents(year: 2026, month: 12, day: 25, hour: 12))!
    let model = try AppModel(directory: dir, clock: { now })

    #expect(model.append("first line\nsecond line", day: model.today, splitLines: false))
    #expect(model.journal.records(on: model.today).count == 1)
    #expect(model.journal.records(on: model.today).first?.text == "first line\nsecond line")

    #expect(model.append("alpha\nbeta", day: model.today, splitLines: true))
    #expect(model.journal.records(on: model.today).count == 3)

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

@Test @MainActor func allViewsLayoutCleanlyAcrossLanguagesAndMaterials() throws {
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
    #expect(model.append("梳理这一周的计划\n散步二十分钟", day: monday, splitLines: true))
    #expect(model.append("重构统一日记工作台与快捷记录", day: monday.adding(days: 1), splitLines: false))
    #expect(model.append("整理原生 Liquid Glass 视觉层次\n补充单元测试", day: monday.adding(days: 2), splitLines: true))
    #expect(model.append("读完两章设计指南", day: monday.adding(days: 3), splitLines: false))
    #expect(model.append("完成 AetherNote 0.3.0 全面改版\n支持秒开随手记与撤销删除", day: model.today, splitLines: true))
    model.setDraft("准备发布最新版本", day: model.today)

    for language in [Language.zh, .en, .ja] {
        model.preferences.language = language
        for material in [MaterialStyle.glass, .paper, .white] {
            model.preferences.material = material
            let tag = "\(language.rawValue)-\(material.rawValue)"
            let shouldSave = previewDir != nil && (material == .glass || (language == .zh && material == .paper))
            let linePath = shouldSave ? "\(previewDir!)/preview-line-\(tag).png" : nil
            let workspaceDayPath = shouldSave ? "\(previewDir!)/preview-workspace-day-\(tag).png" : nil
            let workspaceWeekPath = shouldSave ? "\(previewDir!)/preview-workspace-week-\(tag).png" : nil
            let capturePath = shouldSave ? "\(previewDir!)/preview-capture-\(tag).png" : nil
            let settingsPath = shouldSave ? "\(previewDir!)/preview-settings-\(tag).png" : nil

            try renderPreview(
                LineView(openDay: { _ in }, quickCapture: {}, review: {}, settings: {}, hide: {}).environmentObject(model),
                size: NSSize(width: 1120, height: 356),
                outputPath: linePath
            )

            model.workspaceMode = .day
            try renderPreview(
                WorkspaceView().environmentObject(model),
                size: NSSize(width: 900, height: 640),
                outputPath: workspaceDayPath
            )

            model.workspaceMode = .week
            try renderPreview(
                WorkspaceView().environmentObject(model),
                size: NSSize(width: 900, height: 640),
                outputPath: workspaceWeekPath
            )

            try renderPreview(
                QuickCaptureView().environmentObject(model),
                size: NSSize(width: 540, height: 300),
                outputPath: capturePath
            )

            try renderPreview(
                SettingsView(updates: updates, previewReminder: {}).environmentObject(model),
                size: NSSize(width: 700, height: 540),
                outputPath: settingsPath
            )
        }
    }
}
