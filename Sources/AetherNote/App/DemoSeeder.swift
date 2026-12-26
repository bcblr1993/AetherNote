import Foundation
import AetherNoteCore

/// Seeds isolated QA/demo directories only when `--demo` and an explicit `--data-dir` are passed.
enum DemoSeeder {
    static func seedIfEmpty(directory: URL) throws {
        let disk = JournalDisk(directory: directory)
        guard !FileManager.default.fileExists(atPath: disk.file.path) else { return }
        var journal = Journal()
        let today = Day(Date())
        let now = Date()

        let items: [(Int, DayMood, [(String, Bool, Bool, Bool)])] = [
            (-5, .calm, [
                ("梳理 Q4 关键目标与节奏 #工作", false, false, true),
                ("去公园慢跑 30 分钟 #生活", true, true, false)
            ]),
            (-3, .great, [
                ("完成新架构评审，确认去掉复杂冗余弹窗 #工作", false, false, true),
                ("整理读书笔记：**《设计心理学》** 第四章 #阅读", false, false, false)
            ]),
            (-2, .reflective, [
                ("把日常记录改成「单日直写 + 时间流 + 待办」后顺手很多 #思考", false, false, false),
                ("给项目补充完整自动化测试 #工作", true, true, false)
            ]),
            (-1, .happy, [
                ("和朋友喝了手冲咖啡，聊了很多有意思的产品想法 #生活", false, false, true),
                ("买回明天早餐的面包和牛奶 #生活", true, true, false)
            ]),
            (0, .great, [
                ("正式推出 **AetherNote 1.0**：全新原生 Mac 日记本 #工作", false, false, true),
                ("检查 Apple 公证与 Sparkle 应用内更新配置 #工作", true, true, false),
                ("晚上抽 20 分钟回顾这一周的小事 #生活", true, false, false)
            ])
        ]

        for (offset, mood, entries) in items {
            let d = today.adding(days: offset)
            guard let date = d.date() else { continue }
            try journal.setMood(mood, on: d, now: date)
            for (idx, item) in entries.enumerated() {
                let ts = offset == 0 ? now.addingTimeInterval(TimeInterval(-1800 * (entries.count - idx))) : date.addingTimeInterval(TimeInterval(idx * 1800))
                try journal.append(item.0, on: d, now: ts, splitLines: false, isTask: item.1, isStarred: item.3)
                if item.1 && item.2, let created = journal.records(on: d).last {
                    try journal.toggleTaskCompleted(created.id, on: d, now: ts)
                }
            }
        }
        try disk.save(journal)
    }
}
