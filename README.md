# AetherNote

**把做过的小事，挂在这一周的晾衣绳上。**

A small, native macOS journal. One note per day, up to seven on a playful clothesline, backed by a calm unified workspace and instant quick capture.

[下载 / Download](https://github.com/bcblr1993/AetherNote/releases/latest) · [English guide](docs/guide-en.md) · [测试与发布](docs/verification.md)

![AetherNote 统一日记工作台，Liquid Glass](docs/images/editor.png)

<details><summary>更多 v0.3.0 原生界面截图（晾衣绳 · 随手记 · 本周回顾 · 设置）</summary>

<p><img src="docs/images/clothesline.png" width="760" alt="一周晾衣绳" /></p>
<p><img src="docs/images/capture.png" width="520" alt="⌃⌥N 秒开随手记浮窗" /></p>
<p><img src="docs/images/review.png" width="680" alt="工作台内一键切换本周汇总与导出" /></p>
<p><img src="docs/images/settings.png" width="600" alt="原生侧边栏设置界面" /></p>

</details>

## v0.3.0：全面重构与体验升级

- **统一日记工作台（`⌃⌥J`）**：将原先割裂的单日编辑与周回顾整合为一体式原生分栏工作台。左侧集成本周 7 天预览与颜色条、周导航、日历跳转和 `⌘F` 实时全文搜索；右侧在「单日记录」（`⌘1`）与「本周汇总」（`⌘2`）间一键切换，再也不用在多个弹窗间来回关闭切换。
- **Spotlight 式秒开「随手记」（`⌃⌥N`）**：按下 `⌃⌥N` 或点击晾衣绳「+ 记一行」立即弹出紧凑浮窗，自动聚焦输入框；回车即记、Shift + 回车换行、Esc 关闭，下方直接预览今天最近 3 条记录，并可 `⌘O` 一键进入完整工作台。
- **零菜单直觉编辑与撤销删除**：单日时间线采用单层清晰排版，双击任意记录即可行内编辑（`⌘↩` 保存、`Esc` 取消），悬停直接显示编辑、复制、删除图标；删除记录不再弹出打断式确认框，改为底部「已删除 · 撤销（`⌘Z`）」无感撤销条，完整保留原记录 ID、创建时间与位置。
- **全新视觉与原生 Liquid Glass 层次**：引入统一设计 Token 与连续曲率同心圆角，去除多层灰框嵌套与冗余装饰文案；在 macOS 26/27 上使用原生 `NSGlassEffectView` / `GlassEffectContainer` 玻璃层次，同时保留暖色纸张、极简白纸与系统降低透明度、增加对比度、减弱动态效果的完整四态适配。
- **全新侧边栏设置与精简晾衣绳**：设置页升级为原生 macOS 侧边栏分栏结构（晾衣绳与整理 / 外观与语言 / 轻提醒 / 数据与隐私 / 应用更新），一屏直达无需长滚动；晾衣绳卡片去除冗余底标和常驻提示条，高对比度展示每日记录，点击卡片直达对应日期工作台。

## 功能

- **随手记一行（`⌃⌥N`）**：紧凑浮窗秒开即写；回车追加，Shift + 回车在单条内换行；提交多行时可一键保存为单条多行记录或按行拆分。今天和历史日期都可以补充、修改和删除。
- **统一工作台（`⌃⌥J`）**：单窗口同时查看一周节奏、历史记录、`⌘F` 全文与日期搜索、日历跳转、单日编辑与本周汇总导出（复制整周或导出 Markdown）。
- **一周一条晾衣绳（`⌃⌥L`）**：默认周一到周五，可显示周末；周末已有记录或当天为周末时自动显示，最多七张。支持左右拖动换位、上下弹性回弹、一键或双击绳子按日期整理；拖动不会改变日期或正文。
- **三种材质、三种语言**：Liquid Glass、暖色纸张、极简白纸；简体中文、English、日本語，默认跟随系统。
- **安静的每小时提醒**：一小时没有记录后，只改变菜单栏小标记。无声音、无自动窗口、不抢焦点；睡眠后重新计时，输入时延后，可关闭。
- **应用内更新与备份恢复**：设置或菜单中的“检查更新…”通过 Sparkle 校验签名并安装重启（默认手动检查）；支持导出与校验恢复完整 JSON 备份，并兼容 v0.1.0 起所有历史数据。

## 安装与使用

发布的二进制适用于 **Apple Silicon（M 系列）Mac，macOS 14 或更新版本**。完整 macOS 26/27 原生 Liquid Glass 效果需要 macOS 26+。

1. 从 Releases 下载 DMG，将 AetherNote 拖到 Applications。
2. 打开应用，点击菜单栏便签图标展开晾衣绳，或直接按 `⌃⌥N` 随手记一行、`⌃⌥J` 打开完整工作台。
3. 右键菜单栏图标可快速进入随手记、工作台、周回顾、一键整理、设置或检查更新。
4. 固定按钮让晾衣绳保持显示；未固定时鼠标离开后自动收起。

> 兼容 v0.1.0 / v0.2.0 全部日记、草稿、配色与排列数据，无需迁移。

## 数据与隐私

日记完全保存在本地，不上传内容、不收集使用数据，无账号、云同步或 AI 服务。手动检查更新时会访问官网更新清单；下载更新时连接 GitHub。

数据目录：`~/Library/Application Support/AetherNote/`

- `journal.json`：正文、日期元数据、显示顺序与每日配色。
- `journal.previous.json`：最近一次成功写入之前的滚动备份。
- `drafts.json`：尚未提交的草稿，跨日后可带到今天。
- `preferences.json`：外观和提醒偏好。

## 构建

SwiftUI + AppKit + Swift Package Manager；唯一生产依赖为 Sparkle 2.10.0。

```sh
swift test
python3 scripts/check-localization.py
bash scripts/build-app.sh
open build/AetherNote.app
```

独立演示数据（不会写入正式日记目录）：

```sh
open build/AetherNote.app --args --data-dir "$PWD/work/demo" --demo --editor
```

## 设计来源与许可

晾衣绳的交互意象受到 [Tendedero](https://github.com/alejandrobujan/tendedero) 启发。AetherNote 是独立编写的日记产品，没有复制其源码或素材。

MIT License · AetherNative
