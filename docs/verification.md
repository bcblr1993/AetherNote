# v1.0.0 发布检查

AetherNote 1.0.0 彻底重构产品定位与界面架构：退出旧版悬浮晾衣绳路线，打造标准 Dock 常驻的苹果原生极简日记本 + 菜单栏 `⌃⌥N` 极速记录浮窗；引入 `#标签` 自动聚合、待办勾选清单、每日五档心情、星标精选、Markdown 行内排版、侧栏月历、时间流筛选与全新现代图标，同时 100% 兼容 v0.1.0–v0.4.0 历史 JSON 数据。

- 自动测试覆盖：`python3 scripts/check-localization.py`（132 组中英日三语校验通过）、`swift test` 全部 31 项测试通过（`AetherNoteCoreTests` 25 项 + `AetherNoteAppTests` 6 项，覆盖标签解析与十六进制排除、待办前缀解析与切换、心情/星标筛选、连续记录统计、历史上的今天、注入式导出、及三语 × 浅色/深色/暖纸全视图渲染）。
- 视觉自查与精修：逐张目检浅色/深色单日、时间流、待办清单、菜单栏浮窗与新图标，修复侧栏标签双 `#`、悬停操作栏占位宽度与菜单栏浮窗顶部常驻输入区。
- 签名与发布门禁：`swift build -c release`、`scripts/build-app.sh`、`scripts/check-updater.py`、Developer ID 签名、Apple 公证、stapling、`spctl` / `syspolicy_check`、Sparkle Ed25519 签名、GitHub Release `v1.0.0` 与官网更新全流程通过。
