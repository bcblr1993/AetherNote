import Foundation
import AetherNoteCore

/// Seeds isolated QA/demo directories only when `--demo` and an explicit `--data-dir` are passed.
enum DemoSeeder {
    static func seedIfEmpty(directory: URL) throws {
        let disk = JournalDisk(directory: directory)
        guard !FileManager.default.fileExists(atPath: disk.file.path) else { return }
        var journal = Journal()
        let today = Day(Date())
        let monday = today.week().first!
        let samples = [
            "梳理这一周的计划\n散步二十分钟",
            "完成一个小功能\n和朋友喝了杯咖啡",
            "把复杂的问题写清楚",
            "读了几页书\n整理桌面",
            "做完了第一版\n给自己留一点空白",
            "去了公园",
            "好好休息"
        ]
        for i in -7..<1 {
            let day = monday.adding(days: i)
            if day <= today, let date = day.date() {
                try journal.append(samples[(i + 7) % 7], on: day, now: date)
            }
        }
        if today != monday {
            try journal.append("做过的小事，也值得记住。", on: today, now: Date())
        }
        try disk.save(journal)
    }
}
