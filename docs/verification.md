# v0.3.0 发布检查

本版完成产品交互与视觉体系全面重构：整合单日编辑与周回顾为一体式原生分栏工作台（`⌃⌥J`），新增 Spotlight 式秒开随手记浮窗（`⌃⌥N`），支持双击行内编辑、悬停快捷操作与带原 ID/位置恢复的无感撤销删除（`⌘Z`），升级原生侧边栏设置与收敛的 Liquid Glass 视觉层次，并 100% 保持 v0.1.0/v0.2.0 本地数据格式兼容。

- 自动测试覆盖：`python3 scripts/check-localization.py`（140 组中英日三语条目校验通过）、`swift test` 共 39 项测试通过（`AetherNoteCoreTests` 24 项 + `AetherNoteAppTests` 15 项，覆盖删除返回与原位撤销恢复、单条多行写入、全文与日期搜索、`ClotheslineFocus` 焦点流转、备份恢复、隔离目录运行及中/英/日三语 × 三材质多视图布局渲染）。
- 视觉与布局自查：通过 `NSHostingView` 离屏渲染并逐张目检中文、英文、日文及 Liquid Glass / 暖色纸张下的统一工作台（单日/周汇总）、随手记浮窗、晾衣绳与侧边栏设置，确认无文案截断、无多层嵌套灰框、数字等宽对齐与高对比度可读性；同步刷新 `docs/images/` 与官网展示图。
- 打包、签名、公证与发布门禁：`swift build -c release`、`scripts/build-app.sh`、`scripts/check-updater.py`、隔离 `--data-dir` 实机冒烟启动、Developer ID Application 签名、Apple 公证、stapling、`spctl` / `syspolicy_check`、Sparkle Ed25519 签名验证、GitHub Release 发布与官网 `releases.yaml` / `appcast.xml` 更新全部完成后执行磁盘清理收尾。
