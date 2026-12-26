import Foundation

enum Language: String, Codable, CaseIterable, Identifiable, Sendable {
    case system, zh, en, ja
    var id: String { rawValue }
    var title: String {
        switch self {
        case .system: return "System / 系统"
        case .zh: return "简体中文"
        case .en: return "English"
        case .ja: return "日本語"
        }
    }
    var resolved: Language {
        guard self == .system else { return self }
        let language = Locale.preferredLanguages.first ?? "en"
        return language.hasPrefix("zh") ? .zh : language.hasPrefix("ja") ? .ja : .en
    }
    var locale: Locale { Locale(identifier: resolved == .zh ? "zh_CN" : resolved == .ja ? "ja_JP" : "en_US") }
}

enum Copy {
    // Every row has exactly three translations: Chinese, English, Japanese.
    static let values: [String: [String]] = [
        "unsavedEdit": ["请先保存或取消当前修改，再离开这一天。", "Save or cancel your current edit before leaving this day.", "この日を閉じる前に、変更を保存またはキャンセルしてください。"],
        "unsavedUpdateEdit": ["请先保存或取消当前修改，再退出或安装更新。", "Save or cancel the current edit before quitting or installing the update.", "終了または更新する前に、編集中の変更を保存またはキャンセルしてください。"],
        "fileMenu": ["文件", "File", "ファイル"],
        "windowMenu": ["窗口", "Window", "ウインドウ"],
        "editMenu": ["编辑", "Edit", "編集"],
        "undo": ["撤销", "Undo", "取り消す"],
        "cut": ["剪切", "Cut", "切り取り"],
        "copyMenu": ["复制", "Copy", "コピー"],
        "paste": ["粘贴", "Paste", "ペースト"],
        "selectAll": ["全选", "Select All", "すべてを選択"],
        "today": ["今天", "Today", "今日"],
        "timelineSection": ["时间流", "Timeline", "タイムライン"],
        "tasksSection": ["待办清单", "Tasks", "タスク"],
        "starredSection": ["星标精选", "Starred", "スター付き"],
        "tagsHeading": ["标签", "Tags", "タグ"],
        "daysUnit": ["天", "days", "日"],
        "prevDay": ["上一天", "Previous day", "前の日"],
        "nextDay": ["下一天", "Next day", "次の日"],
        "prevMonth": ["上一月", "Previous month", "前の月"],
        "nextMonth": ["下一月", "Next month", "次の月"],
        "allFilter": ["全部", "All", "すべて"],
        "moodGreat": ["充实", "Great", "充実"],
        "moodHappy": ["开心", "Happy", "うれしい"],
        "moodCalm": ["平静", "Calm", "穏やか"],
        "moodReflective": ["思考", "Reflective", "考えごと"],
        "moodTired": ["疲惫", "Tired", "疲れた"],
        "star": ["星标", "Star", "スター"],
        "toggleTask": ["切换为待办（⌘⇧T）", "Toggle checklist (⌘⇧T)", "タスクに切替（⌘⇧T）"],
        "taskOpen": ["待完成", "Open", "未完了"],
        "taskDone": ["已完成", "Done", "完了"],
        "addTaskToday": ["添加一条待办到今天，回车保存…", "Add a task to today, press Return…", "今日のタスクを追加して Return…"],
        "noTasks": ["目前没有待办事项", "No tasks here", "タスクはまだありません"],
        "noStarred": ["还没有星标记录", "No starred entries yet", "スター付きの記録はありません"],
        "noEntriesYet": ["这一栏还没有记录", "No entries yet", "記録はまだありません"],
        "empty": ["今天做了什么？直接写下来，支持 #标签 和 - [ ] 待办…", "What happened today? Just type — supports #tags and - [ ] tasks…", "今日は何をしましたか？#タグ や - [ ] タスクも使えます…"],
        "placeholder": ["再记一件做过的事…", "Write another line…", "もう一つ書き留める…"],
        "taskPlaceholder": ["写下要做的事…", "Write a task…", "やることを書く…"],
        "composerTip": ["回车记下 · Shift+回车换行 · #标签 · **加粗**", "Return save · Shift+Return newline · #tag · **bold**", "Return 保存 · Shift+Return 改行 · #タグ · **太字**"],
        "nowLabel": ["记下", "Now", "いま"],
        "saveLine": ["记下", "Save", "保存"],
        "add": ["记一行", "Add a line", "一行メモ"],
        "edit": ["修改", "Edit", "編集"],
        "save": ["保存修改", "Save", "保存"],
        "cancel": ["取消", "Cancel", "キャンセル"],
        "delete": ["删除", "Delete", "削除"],
        "futureHint": ["这一天还没到，到当天再开始记录。", "Come back on this day to write.", "当日になったら記録できます。"],
        "copy": ["复制内容", "Copy", "コピー"],
        "copied": ["已复制", "Copied", "コピーしました"],
        "close": ["关闭", "Close", "閉じる"],
        "export": ["导出 Markdown", "Export Markdown", "Markdown 書き出し"],
        "exportDay": ["导出这一天", "Export day", "この日を書き出す"],
        "exported": ["已导出 Markdown", "Exported Markdown", "Markdown を書き出しました"],
        "backedUp": ["已导出备份", "Backup exported", "バックアップを書き出しました"],
        "settings": ["设置", "Settings", "設定"],
        "appearance": ["通用与外观", "General & Appearance", "一般と外観"],
        "language": ["界面语言", "Language", "言語"],
        "colorSchemeLabel": ["浅色与深色模式", "Appearance", "外観モード"],
        "appearanceSystem": ["跟随系统", "System", "システム"],
        "appearanceLight": ["浅色", "Light", "ライト"],
        "appearanceDark": ["深色", "Dark", "ダーク"],
        "theme": ["画布材质", "Surface material", "キャンバスの質感"],
        "glass": ["原生玻璃", "Liquid Glass", "Liquid Glass"],
        "white": ["极简纯白", "Clean Gallery", "クリーン白"],
        "paper": ["暖色纸张", "Warm Paper", "あたたかい紙"],
        "showMenuBar": ["在顶部菜单栏显示速记图标", "Show quick-capture icon in menu bar", "メニューバーに速記アイコンを表示"],
        "motion": ["流畅动画", "Smooth animations", "アニメーション"],
        "reminders": ["轻提醒", "Gentle reminders", "そっとお知らせ"],
        "hourly": ["一小时未记录时轻提醒", "Nudge after an hour without a note", "一時間記録がないときにお知らせ"],
        "reminderInfo": ["只在菜单栏显示小标记。没有声音、不抢焦点、不自动弹窗。休眠后重新计时，正在输入时延后。", "Only a quiet menu bar mark. No sound, focus stealing, or automatic popups. Restarts after sleep and waits while you type.", "メニューバーの小さな印だけ。音や自動ポップアップはありません。スリープ後は再計時し、入力中は待ちます。"],
        "reminderPrompt": ["这一小时，有什么想记下的吗？", "Anything from the past hour worth noting?", "この一時間、書き留めたいことはありますか？"],
        "previewReminder": ["预览轻提醒", "Preview reminder", "お知らせを試す"],
        "dismiss": ["这次先不用", "Not now", "今は大丈夫"],
        "launch": ["登录时启动", "Launch at login", "ログイン時に起動"],
        "data": ["数据与备份", "Data & backup", "データとバックアップ"],
        "localInfo": ["记录完全保存在这台 Mac。零账号、零云端上传、零统计；仅手动检查更新时联网，绝不发送日记正文。", "Your journal stays on this Mac. No account, cloud upload, or analytics. Manual update checks never send your notes.", "記録はこの Mac 内だけ。アカウントや利用状況の収集はありません。更新確認時のみ通信し、メモは送信しません。"],
        "appUpdates": ["关于与更新", "About & updates", "バージョンと更新"],
        "checkUpdates": ["检查更新…", "Check for Updates…", "アップデートを確認…"],
        "updateInfo": ["手动检查，下载签名校验包后由你决定安装重启；不会后台静默下载或强制重启。", "Check manually, verify signed archive, and relaunch when you choose. No silent background downloads or restarts.", "手動で確認し、署名検証後にインストール・再起動します。自動ダウンロードや強制再起動はありません。"],
        "openData": ["打开数据目录", "Open data folder", "フォルダを開く"],
        "backup": ["导出 JSON 备份", "Export JSON backup", "JSON バックアップ"],
        "restore": ["从备份恢复…", "Restore backup…", "バックアップ復元…"],
        "restoreConfirm": ["替换当前记录", "Replace current journal", "現在の記録を置き換える"],
        "restored": ["已从备份恢复", "Backup restored", "バックアップを復元しました"],
        "restoreInvalid": ["所选文件不是有效的 AetherNote 备份。", "The selected file is not valid as an AetherNote backup.", "選択したファイルは有効な AetherNote バックアップではありません。"],
        "restoreWarning": ["备份恢复会替换当前记录。请先导出完整备份。", "Restoring replaces this journal. Export a full backup first.", "復元すると現在の記録が置き換わります。先にバックアップしてください。"],
        "shortcut": ["快捷键：⌃⌥N 菜单栏速记 · ⌃⌥J 主窗口 · ⌘F 搜索 · ⌘T 今天 · ⌘⇧T 切换待办 · ⌘1-4 切换视图", "Shortcuts: ⌃⌥N quick capture · ⌃⌥J main window · ⌘F search · ⌘T today · ⌘⇧T task · ⌘1-4 switch views", "ショートカット：⌃⌥N 速記 · ⌃⌥J メイン · ⌘F 検索 · ⌘T 今日 · ⌘⇧T タスク · ⌘1-4 切替"],
        "quit": ["退出 AetherNote", "Quit AetherNote", "AetherNote を終了"],
        "error": ["未能完成操作", "Unable to complete the action", "操作を完了できません"],
        "ok": ["知道了", "OK", "OK"],
        "saveError": ["记录尚未保存，请检查磁盘空间或数据目录权限。", "Your changes were not saved. Check disk space and folder permissions.", "保存できませんでした。ディスク容量とフォルダの権限を確認してください。"],
        "emptyError": ["先写下一件事吧。", "Write something first.", "まず一つ書いてみましょう。"],
        "longError": ["每条记录最多 4,000 个字符。", "Each entry can contain at most 4,000 characters.", "一件につき 4,000 文字までです。"],
        "futureError": ["这一天还没到，暂时不能记录。", "This date is in the future. Come back on that day.", "未来の日付にはまだ記録できません。"],
        "draft": ["未提交的草稿已保留", "Unsubmitted draft preserved", "未送信の下書きを保存しました"],
        "draftToday": ["将草稿带到今天", "Bring draft to today", "下書きを今日へ"],
        "entry": ["条记录", "entry", "件の記録"],
        "entries": ["条记录", "entries", "件の記録"],
        "welcome": ["把每一天值得留下的小事，好好记下来。", "Keep the moments that matter, one day at a time.", "毎日の大切なできごとを、ここに残そう。"],
        "version": ["版本", "Version", "バージョン"],
        "colorHex": ["十六进制颜色", "Hex color", "16進数カラー"],
        "colorHexHint": ["请输入六位颜色值，例如 #709DB9。", "Enter six hex digits, such as #709DB9.", "#709DB9 のように6桁の値を入力してください。"],
        "colorHexInvalid": ["请输入六位 HEX 色值", "Enter a 6-digit HEX color", "6桁のHEXを入力"],
        "colorPending": ["预览中 · 待应用", "Preview · not applied", "プレビュー・未適用"],
        "dayColor": ["今日点缀色", "Day accent", "今日のカラー"],
        "colorPersonal": ["自选颜色", "Personal", "自分の色"],
        "colorAutomatic": ["自动配色", "Automatic", "おまかせ"],
        "colorPreview": ["效果预览", "PREVIEW", "プレビュー"],
        "customColor": ["自定义颜色", "Custom color", "カスタムカラー"],
        "applyColor": ["应用", "Apply", "適用"],
        "randomColor": ["换个随机颜色", "Surprise me", "ランダムに変える"],
        "colorSaved": ["自动保存", "Saved automatically", "自動保存"],
        "colorHint": ["点缀色会跟随这一天保存，重新打开依然保留。", "This accent stays with the date across restarts.", "この日だけの色として保存されます。"],
        "colorSea": ["雾蓝", "Mist", "ミスト"],
        "colorSage": ["鼠尾草", "Sage", "セージ"],
        "colorIris": ["鸢尾", "Iris", "アイリス"],
        "colorRose": ["玫瑰", "Rose", "ローズ"],
        "colorHoney": ["蜜糖", "Honey", "ハニー"],
        "colorPeach": ["杏桃", "Apricot", "アプリコット"],
        "colorLagoon": ["浅湾", "Lagoon", "ラグーン"],
        "colorSlate": ["岩灰", "Slate", "スレート"],
        "splitAppend": ["按行拆分", "Split lines", "行ごとに追加"],
        "editHint": ["⌘↩ 保存 · Esc 取消", "⌘↩ Save · Esc Cancel", "⌘↩ 保存 · Esc キャンセル"],
        "edited": ["已编辑", "Edited", "編集済み"],
        "search": ["搜索记录、#标签或日期…", "Search notes, #tags, or dates…", "記録・#タグ・日付を検索…"],
        "searchResults": ["搜索结果", "Search Results", "検索結果"],
        "clearSearch": ["清除搜索", "Clear search", "検索をクリア"],
        "noSearchResults": ["没有找到匹配的记录", "No matching entries", "一致する記録がありません"],
        "openStudio": ["打开主窗口", "Open AetherNote", "メインを開く"],
        "openDay": ["打开这一天", "Open day", "この日を開く"],
        "quickCaptureMenu": ["快速记一行…", "Quick capture…", "すばやく記録…"],
        "entryDeleted": ["已删除这条记录", "Entry deleted", "記録を削除しました"],
        "entryRestored": ["已撤销删除", "Entry restored", "削除を取り消しました"]
    ]

    static func text(_ key: String, _ language: Language) -> String {
        guard let row = values[key] else { return key }
        return row[language.resolved == .zh ? 0 : language.resolved == .ja ? 2 : 1]
    }
}
