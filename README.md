# AetherNote

**把每一天值得留下的事，轻轻松松记下来。**

A modern, Apple-native macOS daily journal. Effortless daily capture with `#tags`, interactive checklists, daily moods, starred highlights, inline Markdown, full monthly calendar & 52-week activity heatmap, "On This Day" memories, offline local photo & screenshot attachments, and a `⌃⌥N` menu bar quick capture.

[下载 / Download](https://github.com/bcblr1993/AetherNote/releases/latest) · [测试与发布](docs/verification.md)

![AetherNote 1.2 原生浅色界面](docs/images/editor.png)

<details><summary>更多 v1.2.0 界面截图（日历与年度热力图 · 时间流 · 照片墙 · 待办清单 · 菜单栏速记 · 设置）</summary>

<p><img src="docs/images/calendar.png" width="760" alt="日历与 52 周年度热力图" /></p>
<p><img src="docs/images/review.png" width="760" alt="时间流与心情筛选" /></p>
<p><img src="docs/images/photos.png" width="760" alt="离线照片墙" /></p>
<p><img src="docs/images/clothesline.png" width="760" alt="待办清单视图" /></p>
<p><img src="docs/images/capture.png" width="380" alt="⌃⌥N 菜单栏速记浮窗" /></p>
<p><img src="docs/images/settings.png" width="600" alt="原生侧边栏设置" /></p>

</details>

## 版本演进（v1.0.0 → v1.2.0）

- **v1.2.0 — 离线图片、截图粘贴与高清灯箱**：
  - 在任意日期页按 `⌘V` 直接粘贴剪贴板截图、拖入本地图片或点击图片按钮，离线压缩保存至本地 `media/` 目录（零云端上传）。
  - 单条记录内嵌圆角缩略图，点击弹出全屏高清灯箱（支持复制图片与在访达中定位）；侧栏新增「照片墙（`⌘6`）」集中浏览全部视觉回忆。
- **v1.1.0 — 月历全景、52 周年度热力图与回忆**：
  - 全新「日历与回顾（`⌘3`）」视图：月历全景格、GitHub 风格 52 周热力图、连续记录天数统计、心情分布占比条、「历史上的今天」回忆与一键导出整月 Markdown。
- **v1.0.0 — 彻底重生：原生 Dock 日记本**：
  - 告别旧版悬浮晾衣绳，重构为苹果原生极简双栏日记工作台 + 顶部菜单栏 `⌃⌥N` 极速记录浮窗；支持 `#标签` 自动聚合、`- [ ]` 交互式待办勾选、每日五档心情、星标精选、Markdown 行内排版、双击原位编辑与 `⌘Z` 撤销删除。

## 数据与隐私

完全离线本地存储于 `~/Library/Application Support/AetherNote/`（正文 `journal.json` 与本地图片 `media/` 均使用 700/600 私有权限），零账号、零云端上传、零统计；100% 兼容 `v0.1.0` 起全部历史日记数据。

MIT License · AetherNative
