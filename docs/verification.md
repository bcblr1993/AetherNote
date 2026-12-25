# v0.4.0 发布检查

本版完成整体产品 UI 与代码工程双重构：以极简单页笔记本 + 7 点彩色周轨 + 无边框页内直接书写替代旧式聊天框与厚重侧栏，新增菜单栏原生 `NSPopover` 速记浮窗（`⌃⌥N`）、`⌘F` 搜索命令面板与 `⌘E` 同窗周汇总，并将工程全面拆解为 `App / State / Services / DesignSystem / Components / Features / Support` 模块化结构（注入式 `SystemDialogServing`、`PrivateJSONStore`、独立 `HotkeyManager` / `EdgeRevealController` / `DemoSeeder`）。

- 代码规范与自动测试：`python3 scripts/check-localization.py`（126 组三语条目全目录递归校验通过）、`swift test` 共 39 项测试通过（零编译警告；包含注入式 `MockDialogService` 剪贴板/导出测试、删除原位撤销测试、及中/英/日三语 × 暖纸/白纸/浅色玻璃/深色玻璃全视图布局渲染）。
- 视觉目检自查：逐张检查浅色/深色/暖纸及中/英/日截图，修复英文 `3:30 PM` 左侧时间列换行与设置页语言分段控件超宽溢出，统一日期标题栏色点与「今天」徽标层次。
- 打包、签名公证与发布门禁：`swift build -c release`、`scripts/build-app.sh`、`scripts/check-updater.py`、隔离 `--data-dir` 实机冒烟运行、Developer ID Application 签名、Apple 公证、stapling、`spctl` / `syspolicy_check`、Sparkle Ed25519 签名验证、GitHub Release 发布与官网 `releases.yaml` / `appcast.xml` 更新及发布后磁盘清理均完成后收尾。
