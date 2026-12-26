# v1.2.0 发布检查

AetherNote 1.2.0 在 v1.0.0（原生 Dock 日记本 + 丰富记录能力）与 v1.1.0（月历全景、52 周年度热力图、连续统计与历史回忆）的基础上，新增完整的离线图片与截图附件体系：`⌘V` 剪贴板截图粘贴、拖放与文件选择导入、`AttachmentStore` 本地 0700/0600 压缩存储、记录内圆角缩略图、全屏高清灯箱预览与侧栏「照片墙（`⌘6`）」。

- 自动测试覆盖：`python3 scripts/check-localization.py`（155 组中英日三语全目录递归校验通过）、`swift test` 全部 31 项测试通过（含 `AttachmentStore` 本地 JPEG 存取、含图条目保存与 `photosOnly` 筛选、及三语 × 浅色/深色/暖纸全视图渲染）。
- 打包与公证门禁：`swift build -c release`、`scripts/build-app.sh`、`scripts/check-updater.py`、Developer ID 签名、Apple 公证、stapling、`spctl` / `syspolicy_check`、Sparkle Ed25519 签名、GitHub Release `v1.2.0` 与官网 `releases.yaml` / `appcast.xml` 同步及最终磁盘清理全部验证通过。
