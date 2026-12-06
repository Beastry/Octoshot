# Octoshot · 一酱

**八只手，一次截完**

[Octoshot](https://github.com/Beastry/Octoshot) 是一款开源（GPL-3.0-only）的 macOS 原生截图工具：基于 Swift、SwiftUI + AppKit 与 ScreenCaptureKit，强调**本机处理**与**隐私优先**，面向科研写作者与开发者。菜单栏常驻、无 Dock 图标；简体中文系统下显示名为 **一酱**。应用图标为原创卡通章鱼 mascot（半眯眼、略带嫌弃的表情，举着取景框——与任何既有版权角色无关）。

正式发布版本仅支持 Apple Silicon（arm64）；Intel Mac 请保留旧版。内置 MLX 与 llama AI 均仅支持 Apple Silicon。

## 现已可用

- **区域 / 窗口 / 全屏**截图与全局快捷键；区域选择时 **模式条**（S 截图 / R 滚动拼接 / V 视频 / G GIF / L LaTeX / T 图或表）
- **滚动截图**：滚轮采集多帧并纵向拼接；可选自动滚动（需辅助功能权限）
- **屏幕录制**：ScreenCaptureKit 区域或全屏 H.264 MP4；**GIF** 定时帧导出；录制中浮动 **停止** 面板与菜单栏指示
- **快速访问**浮层缩略图：复制、保存、标注、关闭、拖出；**推测式 top-1 智能操作**（本机分类，需点 Apply）
- **标注**窗口：箭头、矩形、文字、马赛克、撤销、复制/保存
- **设置**（侧边栏）：通用、快捷键、捕获、**录制**、标注、AI、开发者（含 Agent/CLI）、关于；版本号显示在侧栏底部
- **首次运行引导**：屏幕录制、快捷键接管、Ollama 可选配置
- **菜单栏**：捕获项旁显示快捷键、最近截图、打开保存文件夹、Clips 库
- **本机 AI（嵌入式）**：SmolVLM2-500M MLX 4-bit（~292MB）与 pix2tex-mfr Q4（~18MB）按需下载至 `~/Library/Application Support/Octoshot/Models/`；设置 → AI 显示进度与磁盘占用；Ollama 为可选回退（默认关闭且安装嵌入式模型后保持关闭）
- **系统截图快捷键**：读取 `symbolichotkeys.plist`，支持用 ⌘⇧3/4/5 接管并引导关闭系统快捷键

### 快捷键与误触发恢复

在 **设置 → 快捷键** 中修改区域、窗口、全屏快捷键，立即生效并在重启后保留；菜单栏捕获项显示当前快捷键。录入时会拒绝并提示与其他 Octoshot 快捷键或仍启用的 macOS 截图快捷键冲突的组合；设置页也会持续提示已保存的冲突。无法可靠检测所有第三方应用的全局快捷键。

- **区域选择**：按 **Esc**、点击可见的 **取消捕获 (Esc)** 按钮，或选择菜单栏 **取消捕获**；右键取消也仍可用。取消后关闭全部选择浮层，不生成文件。
- **滚动截图**：按 **Esc**、点击浮动面板的取消按钮、关闭面板，或选择菜单栏 **取消捕获**，丢弃尚未完成的帧并关闭面板，不生成文件；只有点击 **完成** 才会拼接并按现有截图设置处理。
- **视频 / GIF 录制**：按 **Esc**、点击浮动 **停止录制 (Esc)** 按钮，或选择菜单栏 **停止录制**。停止会移除录制控件；这是停止并完成录制，而非丢弃：按现有行为，已录制的视频 / 非空 GIF 会保存为临时目录中的文件，并可能显示快速访问缩略图。尚未开始的录制或失败的临时输出会清理，不改变既有保存策略。

捕获 / 录制活动期间，即使平时隐藏菜单栏图标，也会临时显示恢复入口。Esc 在其他应用获得焦点时取决于 macOS 是否允许全局按键监听；浮动按钮和菜单栏入口不依赖该监听权限。

## 轻量本地收纳

从菜单栏 **截图历史…** 打开现有历史窗口，工具栏的 **添加链接** / **添加笔记** 可手动收纳一个 HTTP(S) 链接或一条短笔记。截图、链接、笔记在同一列表中按时间从新到旧显示（截图使用文件修改时间，沿用保存文件夹扫描，最多显示最近 500 张）。列表上方提供极简文本过滤，对链接网址、笔记正文和已显示的截图文件名进行不区分英文字母大小写的子串匹配；清空输入或关闭后重新打开窗口恢复完整列表，过滤词仅保留在内存中、不写入磁盘。这不是搜索引擎产品，也不提供分类筛选。选中链接可复制网址、在默认浏览器打开或删除；选中笔记可在右侧滚动阅读完整内容，通过详情操作栏或右键菜单中的 **复制** 将正文以纯文本复制到剪贴板，或删除笔记。复制不会修改本地记录或列表。

已保存的链接和笔记可通过详情区或右键菜单中的 **编辑链接** / **编辑笔记** 修改并保存，原创建时间和列表排序保持不变；取消编辑不会写入磁盘。链接与笔记仅以 JSON 保存在本机 `~/Library/Application Support/Octoshot/Inbox/items.json`，重启应用后保留。截图仍位于设置中的保存文件夹，不会复制到收纳目录；删除截图仍移至废纸篓并移出菜单栏最近截图，删除链接或笔记仅移除对应 JSON 记录。原有 **Clips** 库入口和图表摘录保持独立。不自动采集剪贴板、不上传，也不提供账号或跨设备同步。

## 一酱日记：生产采集循环

日记**默认关闭**。只有在设置中主动开启后，运行中的应用才每 15 秒使用已有辅助功能信任读取本机前台活动；不主动请求辅助功能或屏幕录制授权，不采集像素。设置和菜单栏提供状态与暂停 / 恢复（默认暂停 60 分钟），CLI/MCP 复用同一暂停状态。关闭或暂停立即停止采样并结束会话，暂停到期自动恢复；锁屏或数据源不可用时跳过，不把这段时间计入上一个应用。

沿用现有排除清单、隐私浏览 / 安全输入过滤与脱敏，数据只写入现有本机加密日记库，可由日报和 `octoshot diary timeline` 读取，不上传。隐私窗口识别仍是基于现有来源的尽力检测，并非所有浏览器的隐私保证。CI / 单测仅用假数据源、假锁屏状态、临时目录和内存钥匙，不触发录屏或辅助功能 TCC；无 XCTest 的本机验证可运行 `bash Scripts/test-diary-capture.sh`（macOS 26.5 SDK）。真实应用冒烟另行进行。

## Agent 接口（#13）

构建后可在 DerivedData 或安装路径使用 **`octoshot`** CLI，以及 **`octoshot mcp`**（stdio MCP 服务）。核心能力在 **`OctoshotCore`** 框架中，与 GUI 应用共享。默认仅访问本机；需已授予屏幕录制权限。

**Cursor / Claude Code MCP 配置示例**（路径请改为你本机构建产物）：

在 Octoshot **设置 → Developer** 中点击 **Install Command Line Tool**，将 `octoshot` 安装到 `/usr/local/bin/octoshot`（符号链接到 `Octoshot.app/Contents/Helpers/octoshot`，避免与 `MacOS/Octoshot` 主程序在大小写不敏感磁盘上冲突）。

```json
{
  "mcpServers": {
    "octoshot": {
      "command": "/usr/local/bin/octoshot",
      "args": ["mcp"]
    }
  }
}
```

Claude Desktop（`claude_desktop_config.json`）同样使用 `command` + `args: ["mcp"]`。工具包括：`capture_screen`、`capture_window`、`list_windows`、`list_displays`、`ocr`、`auto_redact`、`ask_ai`、`to_latex`、`extract_table`、`annotate`、`record_start`、`record_stop`。

URL 示例：`octoshot://capture?mode=fullscreen`（区域/窗口模式会打开应用内交互流程）；`octoshot://record?action=start&mode=fullscreen&format=video`；`octoshot record stop`（通过 URL 唤起应用）。任何应用或网页都能打开这些链接，因此直接截全屏或开始录屏的请求默认会先弹窗确认（设置 → 开发者 → URL 协议，可改为始终允许或关闭）；截图固定保存到存储文件夹，链接无法指定路径。

## 环境要求

- macOS **14.0** 或更高
- Xcode **15+**（Swift 5.9）
- [XcodeGen](https://github.com/yonaskolb/XcodeGen)（生成 Xcode 工程）

## 构建与运行

```bash
brew install xcodegen
git clone https://github.com/Beastry/Octoshot.git
cd Octoshot
xcodegen generate
open Octoshot.xcodeproj
```

在 Xcode 中选择 **Octoshot** scheme，按 **⌘R** 运行。

本地签名：默认团队 ID 在 `Config/Signing.xcconfig`（可复制 `Config/Signing.xcconfig.sample` 自定义）。避免空 `DEVELOPMENT_TEAM` 导致 ad-hoc 签名与屏幕录制权限失效。

命令行构建：

```bash
xcodegen generate
DERIVED="$PWD/.derivedData"
xcodebuild -derivedDataPath "$DERIVED" -scheme octoshot-cli -configuration Debug build
xcodebuild -derivedDataPath "$DERIVED" -scheme Octoshot -configuration Debug build
```

首次使用请在 **系统设置 → 隐私与安全性 → 屏幕录制** 中允许 Octoshot（简体系统列表中可能显示为 **一酱**）。

## 签名与屏幕录制权限

macOS 将**屏幕录制**权限绑定到应用的 **Bundle ID 与代码签名**。请使用稳定的 **Apple Development** 签名进行本地调试；避免长期依赖 ad-hoc 签名（`CODE_SIGN_IDENTITY=-`），否则权限状态容易与系统设置不一致。

- **Bundle ID**：`com.neardws.Octoshot`
- 从旧版 MacShot 更名后，即使曾在旧 Bundle ID 下授权，也需在系统设置中**重新允许** Octoshot。

重置屏幕录制权限（更换签名、迁移 Bundle ID 或权限卡住时）：

```bash
tccutil reset ScreenCapture com.neardws.Octoshot
```

然后重新打开应用并在 **隐私与安全性 → 屏幕录制** 中启用。应用内会通过 **ScreenCaptureKit**（`SCShareableContent`）校验权限，因 CoreGraphics 预检 API 可能滞后于真实 TCC 状态。

## 应用内更新（Sparkle）

从本分支构建的新版本通过 Sparkle 2 检查 [GitHub Releases appcast](https://github.com/Beastry/Octoshot/releases/latest/download/appcast.xml)。签名流程只准备草稿；人工审核后发布为 stable/latest 才会切换更新。菜单栏或 **设置 → 关于** 中可选择 **检查更新…**。已安装的 0.3.2 及更早版本仍请求旧域名（当前 404），不会自动迁移；Pages feed 也不会随 Releases 自动更新。兼容计划和维护者流程见 [Docs/sparkle.md](Docs/sparkle.md)。

## 参与贡献

欢迎 Issue 与 Pull Request：[Beastry/Octoshot](https://github.com/Beastry/Octoshot)。请先 `xcodegen generate` 再构建；修改应用图标可运行 `python3 Scripts/generate_icons.py`。

## 截图自动化安全

通过 CLI、MCP 或 `octoshot://` 发起的 `record start` 默认会在一酱（Octoshot）中请求确认。
记住的 URL 授权绑定到调用进程的代码签名指定要求（designated requirement），而非仅绑定 Bundle ID 或路径。
浏览器及已注册的 HTTP/HTTPS 处理程序不能被永久允许；旧版仅存字符串的允许记录会被忽略。
旧版全局“始终允许”策略现在仍会请求确认，除非调用方的签名已验证且已记住授权。区域录屏也会先确认，再打开区域选择。
截图按设置使用 PNG/JPEG 编码。自动生成的文件名和未指定扩展名的 CLI 路径使用 `.png`/`.jpg`；显式指定的扩展名会保留，即使它与配置的编码不一致。
自动命名的文件采用独占创建，并在重名时追加编号，避免覆盖其他截图。
无效的显示器 ID 会返回错误并列出可用 ID，不会静默改为截取其他显示器。

## 许可证

本仓库的**第一方**源代码、文档、脚本、网站文案与原创图像（含原创章鱼吉祥物）以 **GNU GPL 第 3 版且仅第 3 版** 提供。

- SPDX：`GPL-3.0-only`
- 许可证全文（未经修改的 GNU GPL v3）：[LICENSE](LICENSE)
- 版权：Copyright (c) 2026 [neardws](https://github.com/neardws)
- 范围说明：[LICENSES/README.md](LICENSES/README.md)

本项目只授予 GPL 第 3 版，不包含“或任何后续版本”的选择。

在此变更之前，仓库以 MIT 许可证分发，版权人为 neardws。MIT 授权不可撤销。已经按 MIT 取得的副本——包括带有 MIT `LICENSE` 的历史提交，以及据此构建的发行版——仍可按 MIT 使用**那一份副本**。原来的版权行和许可声明原样保存在 [LICENSES/MIT-legacy.txt](LICENSES/MIT-legacy.txt)。该文件记录的是变更前的授权，不是当前第一方树的许可证。

Git 历史里还有在 MIT 时期提交的贡献（包括 skywalker）。本次变更不新增版权人，也不收回这些贡献已经给出的 MIT 许可。MIT 与 GPL-3.0-only 兼容，因此当前树可以按 GPL-3.0-only 分发，同时保留上述 MIT 声明。

第三方组件、Sparkle、模型权重及其原有归属保持不变，不随第一方代码改为 GPL。Sparkle 2 仍是 `project.yml` 中的外部包（sparkle-project/Sparkle，from 2.10.0）。模型与 llama.cpp 的既有许可说明见 [Docs/EMBEDDED_AI.md](Docs/EMBEDDED_AI.md)。

---

# Octoshot · 一酱

**Eight arms, one shot.**

[Octoshot](https://github.com/Beastry/Octoshot) is an open-source (**GPL-3.0-only**) native macOS screenshot app built with Swift, SwiftUI + AppKit, and ScreenCaptureKit. It is **on-device** and **privacy-first**, aimed at **researchers and developers**. The app lives in the menu bar (no Dock icon). On Simplified Chinese systems the display name is **一酱**. The mascot is an **original** cartoon octopus with a deadpan, half-lidded, slightly grumpy look, holding a crop viewfinder—not based on any copyrighted character.

## Available now

- **Area, window, and fullscreen** capture with global hotkeys; **mode bar** on area select (S screenshot / R scroll stitch / V video / G GIF / L LaTeX / T figure or table)
- **Scrolling capture**: scroll-wheel frames stitched vertically; optional auto-scroll (Accessibility)
- **Screen recording**: ScreenCaptureKit region or fullscreen H.264 MP4; **GIF** frame export; floating **Stop** control and menu bar indicator while recording
- **Quick access** floating thumbnail: copy, save, annotate, close, drag-out; **speculative top-1 smart actions** (on-device classify; Apply to copy)
- **Annotate** window: arrow, rectangle, text, pixelate, undo, copy/save
- **Settings** sidebar: General, Shortcuts, Capture, **Recording**, Annotation, AI, Developer (Agent/CLI), About — version in the sidebar footer
- **First-run onboarding**: Screen Recording, shortcut takeover, optional Ollama setup
- **Menu bar**: shortcuts beside capture actions, recent files, open save folder, Clips library browser
- **Embedded local AI (Apple Silicon only)**: SmolVLM2-500M MLX 4-bit (~292MB) + pix2tex-mfr Q4 (~18MB) on-demand downloads to Application Support; Settings → AI progress & disk usage; optional Ollama fallback (off by default when embedded models are installed). Release builds of the app and CLI are arm64-only; Intel Macs must stay on an older release.
- **macOS screenshot hotkeys**: reads `symbolichotkeys.plist`, optional ⌘⇧3/4/5 takeover with Keyboard settings guidance

### Shortcuts and accidental-trigger recovery

Configure area, window, and fullscreen hotkeys in **Settings → Shortcuts**; changes apply immediately, survive relaunch, and appear beside the menu-bar capture actions. Recording a shortcut rejects and warns about duplicates within Octoshot or still-enabled macOS screenshot shortcuts; saved conflicts also remain visible in Settings. Not all third-party app global hotkeys can be reliably detected.

- **Area selection**: press **Esc**, click the visible **Cancel Capture (Esc)** button, or choose **Cancel Capture** in the menu bar. Right-click still cancels too. All selection overlays disappear without creating a file.
- **Scrolling capture**: press **Esc**, use the floating panel's cancel button, close the panel, or choose **Cancel Capture** in the menu bar. Cancellation discards unfinished frames, closes the panel, and creates no file. Only **Done** stitches and processes the image according to existing screenshot settings.
- **Video / GIF recording**: press **Esc**, click the floating **Stop Recording (Esc)** button, or choose **Stop Recording** in the menu bar. The recording controls disappear. Stop finalizes rather than discards: existing behavior saves recorded video / nonempty GIF output in the temporary directory and may show a quick-access thumbnail. A recording stopped before startup, or failed temporary output, is cleaned up; the save policy is unchanged.

The menu-bar recovery entry temporarily appears during capture / recording even if the icon is normally hidden. Esc while another app has focus depends on macOS allowing global key monitoring; the floating buttons and menu-bar actions do not depend on that permission.

## Lightweight local inbox

Open the existing **Screenshot History…** menu-bar entry and use **Add Link** / **Add Note** in its toolbar to manually save an HTTP(S) link or a short note. Screenshots, links, and notes share one newest-first list (screenshots use file modification time and the existing save-folder scan, showing up to 500 recent images). A minimal text field above the list filters link URLs, note bodies, and displayed screenshot filenames using case-insensitive Latin substring matching. Clearing it or closing and reopening the window restores the full list; the query stays in memory and is never written to disk. This is not a search-engine product and does not offer category filters. Select a link to copy its URL, open it in the default browser, or delete it; select a note to scroll through its full text in the detail pane, use **Copy** in the detail action bar or context menu to copy its body to the clipboard as plain text, or delete it. Copying does not modify local records or the list.

Saved links and notes can be edited using **Edit Link** / **Edit Note** in the detail pane or context menu, keeping their original creation time and list order; canceling an edit does not write to disk. Links and notes persist across app relaunches in local JSON at `~/Library/Application Support/Octoshot/Inbox/items.json`. Screenshots stay in the configured save folder and are not copied into the inbox directory. Screenshot deletion still moves the file to Trash and removes it from menu-bar recents; deleting a link or note removes only its JSON record. The existing **Clips** library and figure/table clips remain separate. There is no automatic clipboard ingestion, upload, account, or multi-device sync.

## Yijiang Diary: production capture loop

Diary is **off by default**. Explicitly enabling it in Settings starts local foreground-activity polling every 15 seconds while the app runs, using existing Accessibility trust only. It never requests Accessibility or Screen Recording consent and does not capture pixels. Settings and the menu bar expose status and pause/resume (60 minutes by default); CLI/MCP share the same pause state. Disabling or pausing immediately stops sampling and finishes the session; pause expiry resumes automatically. Locked or unavailable observations are skipped without attributing that time to the previous app.

The existing exclusions, private-browsing / secure-input filtering, and masking remain in use. Records stay in the existing local encrypted diary store, readable by reports and `octoshot diary timeline`, with no upload. Existing private-window detection is best-effort, not a universal browser privacy guarantee. CI and unit tests use fake sources/lock states, temporary storage, and in-memory keys without triggering Screen Recording or Accessibility TCC. Run `bash Scripts/test-diary-capture.sh` for the independent non-XCTest suite (macOS 26.5 SDK). Real-app smoke checks are separate manual work.

## Agent interface (#13)

Build the **`octoshot`** CLI and run **`octoshot mcp`** for a stdio MCP server. Shared logic lives in the **`OctoshotCore`** framework (used by the app, CLI, and MCP). Local-only by default; requires Screen Recording permission.

Use **Settings → Developer → Install Command Line Tool** to install `octoshot` at `/usr/local/bin/octoshot` (symlink to `Octoshot.app/Contents/Helpers/octoshot`).

**Cursor / Claude Code** (`mcp.json`):

```json
{
  "mcpServers": {
    "octoshot": {
      "command": "/usr/local/bin/octoshot",
      "args": ["mcp"]
    }
  }
}
```

MCP tools: `capture_screen`, `capture_window`, `list_windows`, `list_displays`, `ocr`, `auto_redact`, `ask_ai`, `to_latex`, `extract_table`, `annotate`, `record_start`, `record_stop`. URL examples: `octoshot://capture?mode=window`; `octoshot://record?action=start&format=gif`; CLI `octoshot record stop` (opens the app via URL). Because any app or web page can open these links, requests that capture the full screen or start a recording on their own ask for confirmation by default (Settings → Developer → URL scheme: always allow or off); screenshots always go to the save folder, and links cannot choose the path.

### Embedded AI (SmolVLM2 + pix2tex)

- **Vision**: `mlx-community/SmolVLM2-500M-Video-Instruct-mlx-4bit` via pinned [mlx-swift-lm 2.29.3](https://github.com/ml-explore/mlx-swift-lm) (`MLXVLM` + `MLXLMCommon` in `project.yml`).
- **LaTeX**: `cstr/pix2tex-mfr-gguf` via bundled or auto-downloaded `llama-mtmd-cli` (`Scripts/fetch-llama-mtmd.sh`, Application Support fallback).
- **CI** does not download ML weights; builds MLX on macOS Apple Silicon when `EMBEDDED_MLX=1` (see `Config/EmbeddedAI.xcconfig`).
- **Bundled llama runtime**: only `llama-mtmd-cli` and its nine runtime libraries (including CPU, BLAS, Metal, and RPC backends), with version aliases preserved as symlinks. Offline builds can run `LLAMA_TARBALL=/path/to/llama-b11514-bin-macos-arm64.tar.gz bash Scripts/fetch-llama-mtmd.sh`. Refresh an older helper cache once before rebuilding.

## Requirements

- macOS **14.0** or later
- Xcode **15+** (Swift 5.9)
- [XcodeGen](https://github.com/yonaskolb/XcodeGen)

## Build & run

```bash
brew install xcodegen
git clone https://github.com/Beastry/Octoshot.git
cd Octoshot
xcodegen generate
open Octoshot.xcodeproj
```

Select the **Octoshot** scheme in Xcode and press **⌘R** (builds the `octoshot-cli` target first, producing the `octoshot` binary and embedding it at `Octoshot.app/Contents/Helpers/octoshot` — not `MacOS/`, which collides with the `Octoshot` executable on case-insensitive volumes).

Signing: default team in `Config/Signing.xcconfig` (see `.sample` for overrides). Do not leave `DEVELOPMENT_TEAM` empty or TCC may treat each build as a new app.

```bash
xcodegen generate
DERIVED="$PWD/.derivedData"
xcodebuild -derivedDataPath "$DERIVED" -scheme octoshot-cli -configuration Debug build
xcodebuild -derivedDataPath "$DERIVED" -scheme Octoshot -configuration Debug build
```

Grant **Screen Recording** under **System Settings → Privacy & Security** on first run (may appear as **一酱** in Chinese locales).

## Signing & Screen Recording (TCC)

macOS ties Screen Recording to your app’s **bundle ID and code signature**. Use a stable **Apple Development** identity for local builds; ad-hoc signing often breaks or confuses TCC.

- **Bundle ID**: `com.neardws.Octoshot`
- After renaming from legacy MacShot, you must **re-grant** Screen Recording even if an older build was allowed.

```bash
tccutil reset ScreenCapture com.neardws.Octoshot
```

Relaunch the app and enable it again under **Privacy & Security → Screen Recording**. The UI verifies access via **ScreenCaptureKit** because `CGPreflightScreenCaptureAccess()` can lag TCC.

## In-app updates (Sparkle)

New builds from this branch use Sparkle 2 to read the [GitHub Releases appcast](https://github.com/Beastry/Octoshot/releases/latest/download/appcast.xml). The workflow prepares a draft only; human publication as stable/latest enables delivery. Use **Check for Updates…** from the menu bar or **Settings → About**. Already-installed v0.3.2 and earlier clients still request the old domain (currently 404) and are not migrated. Pages is no longer the official new-build feed and is not updated automatically by Releases. The separate compatibility plan, maintainer signing, and appcast generation are documented in [Docs/sparkle.md](Docs/sparkle.md).

## Contributing

Issues and pull requests are welcome at [Beastry/Octoshot](https://github.com/Beastry/Octoshot). Run `xcodegen generate` before building; regenerate icons with `python3 Scripts/generate_icons.py` when needed.

## Capture automation safety

`record start` through CLI, MCP, or `octoshot://` asks for consent by default.
Remembered URL consent is bound to the sending process's code-signing designated
requirement, not just its bundle ID or path. Browsers and registered HTTP/HTTPS
handlers cannot be permanently allowed; old string-only allow entries are ignored.
The legacy global “Always allow” policy now asks unless the caller has a verified,
remembered signature. Region recording requests also ask before opening selection.
Capture output uses the configured PNG/JPEG encoding. Auto-generated names and
extensionless CLI paths use `.png`/`.jpg`; an explicitly supplied extension is
preserved even if it differs from the configured encoding. Auto-named files use
exclusive creation and numbered suffixes to avoid overwriting other captures.
Invalid display IDs return an error listing available IDs rather than silently
capturing another display.

## License

**First-party** source, documentation, scripts, website copy, and original artwork in this repository (including the original octopus mascot) are released under the **GNU General Public License, version 3 only**.

- SPDX: `GPL-3.0-only`
- Unmodified GNU GPL v3 text: [LICENSE](LICENSE)
- Copyright (c) 2026 [neardws](https://github.com/neardws)
- Scope: [LICENSES/README.md](LICENSES/README.md)

This grant is version 3 only. It does not include the option of any later GPL version.

Before this change the repository was distributed under the MIT License, Copyright (c) 2026 neardws. That MIT grant is irrevocable. Anyone who already received a copy under MIT — including historical commits that still contain the MIT `LICENSE`, and builds made from them — keeps the MIT rights for **that copy**. The original copyright line and permission notice are preserved verbatim in [LICENSES/MIT-legacy.txt](LICENSES/MIT-legacy.txt). That file records the earlier grant. It is not the license for the current first-party tree.

Git history also includes contributions made while the project license was MIT, including commits by skywalker. This change does not name a new copyright owner and does not revoke the MIT permission those contributions already granted. MIT is compatible with GPL-3.0-only, so the current tree is distributed under GPL-3.0-only while that preserved MIT notice stays in place.

Third-party components, Sparkle, model weights, and their existing attributions stay on their own licenses. Sparkle 2 remains an external package in `project.yml` (sparkle-project/Sparkle, from 2.10.0). Model and llama.cpp attributions already recorded in the repo are unchanged; see [Docs/EMBEDDED_AI.md](Docs/EMBEDDED_AI.md) and [LICENSES/README.md](LICENSES/README.md).
