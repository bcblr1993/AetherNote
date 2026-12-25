# AetherNote

**把做过的小事，轻轻松松写在这一周里。**

A quiet, native macOS daily journal. Inspired by the clarity of paper notebooks, a 7-dot weekly rhythm, instant menu bar capture, and an optional playful clothesline.

[下载 / Download](https://github.com/bcblr1993/AetherNote/releases/latest) · [English guide](docs/guide-en.md) · [测试与发布](docs/verification.md)

![AetherNote v0.4.0 极简日记本，暖色纸张](docs/images/editor.png)

<details><summary>更多 v0.4.0 界面截图（菜单栏速记 · 本周回顾 · 晾衣绳 · 暗色玻璃 · 设置）</summary>

<p><img src="docs/images/capture.png" width="380" alt="菜单栏原生速记浮窗（NSPopover）" /></p>
<p><img src="docs/images/review.png" width="540" alt="同窗一键切换本周回顾与导出" /></p>
<p><img src="docs/images/clothesline.png" width="760" alt="极简风格一周晾衣绳" /></p>
<p><img src="docs/images/settings.png" width="600" alt="原生侧边栏设置" /></p>

</details>

## v0.4.0：全面重构设计哲学与工程架构

- **彻底告别聊天框与厚重侧边栏**：全新极简「单页笔记本」布局（`⌃⌥J`），顶部以标志性 **7 点彩色周轨** 呈现一周节奏与每日颜色，主画布留白克制、专注阅读与书写。
- **真正无边框的行内直接书写**：不再有带边框的底部输入框和发送按钮；打开当天即可直接在页面上写下内容，回车落行、Shift + 回车换行，仅在输入时轻柔浮现上下文操作。
- **菜单栏原生速记浮窗（`NSPopover` · `⌃⌥N`）**：左键点击菜单栏图标或按 `⌃⌥N`，直接在菜单栏下方展开紧凑速记本，内置 7 点周轨与直接行内书写，点外面自动收起，并可 `⌘O` 展开完整窗口。
- **直觉编辑、命令面板搜索与撤销删除**：双击任意记录即可原位行内编辑（`⌘↩` 保存、`Esc` 取消），悬停显示编辑/复制/删除快捷图标；删除后提供无感撤销条（`⌘Z`），原位保留原 ID 与时间戳。`⌘F` 唤起命令面板式全文/日期搜索，`⌘E` 一键切换本周汇总与 Markdown 导出。
- **模块化工程架构重构**：按 `App / State / Services / DesignSystem / Components / Features / Support` 拆解所有单体文件，抽离可注入的 `PrivateJSONStore` 与 `SystemDialogServing` 服务层，消除 AppKit 弹窗与状态逻辑耦合，修复 CI 配置并扩充测试覆盖。

## 快捷键与使用

- `⌃⌥N` 或左键菜单栏图标：打开 / 收起菜单栏速记浮窗
- `⌃⌥J`：打开完整极简日记本窗口
- `⌃⌥L`：展开 / 收起一周晾衣绳（可选，支持拖拽排序与双击绳子整理）
- `⌘F`：全文与日期搜索 · `⌘E`：切换本周汇总与 Markdown 导出 · `⌘[` / `⌘]`：切换上一天 / 下一天 · `⌘T`：回到今天 · `⌘Z`：撤销刚删除的记录

> 100% 兼容 v0.1.0 / v0.2.0 / v0.3.0 本地日记、草稿、配色与排列数据，无需迁移。

## 数据与隐私

日记完全保存在本机 `~/Library/Application Support/AetherNote/`，零账号、零云端上传、零统计；仅手动「检查更新…」时通过 Sparkle 访问更新清单与 GitHub 发布包。

## 构建与测试

```sh
python3 scripts/check-localization.py
swift test
swift build -c release
bash scripts/build-app.sh
```

MIT License · AetherNative
