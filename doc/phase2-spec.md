# Filebin macOS App — Phase 2 开发规格书

> 完整窗口 UI 实现（UploadView + HistoryView + SettingsView + 数据打通）

---

## Task 6: UploadView.swift — 完整上传 Tab

### 布局结构

```
┌──────────────────────────────────┐
│ ┌──────────────────────────────┐ │
│ │   📁 拖拽文件到此处            │ │  ← Drop Zone
│ │    或 [选择文件]               │ │     点击 = NSOpenPanel
│ └──────────────────────────────┘ │
│                                  │
│ 待上传 (N) ────────── [清空]      │  ← 仅在有文件时显示
│ 📄 filename1               ✕    │
│ 🖼️ filename2               ✕    │
│                                  │
│ 📦 [Bin名称，留空随机]  [发送]    │
│ ───────────────────────────────  │
│ ↗️ 最近上传                        │
│ 📄 report.pdf   → abc123  查看→  │  ← 点击跳转到历史 tab
│ 🗜️ archive.zip  → def456  查看→  │
└──────────────────────────────────┘
```

### 状态

- **空状态**: 只有 Drop Zone + 最近上传
- **暂存态**: Drop Zone 缩小，显示文件列表 + 发送按钮
- **上传中**: 进度条（每个文件独立）
- **完成态（聚焦）**: 绿色✅ + 链接 + 复制按钮 + 返回按钮
- **完成态（离焦）**: 自动收起弹窗

### 代码要求

```swift
import SwiftUI
import UniformTypeIdentifiers

struct UploadView: View {
    @State private var stagedFiles: [FileItem] = []
    @State private var binName: String = ""
    @State private var uploadState: UploadState = .idle
    @State private var uploadedURL: String?
    @State private var uploadedFileCount: Int = 0
    @AppStorage("recentUploads") private var recentUploadsData: Data = Data()
    
    // 模拟的最近上传数据（Phase 2 先用模拟数据）
    struct RecentItem: Identifiable {
        let id = UUID()
        let icon: String
        let filename: String
        let binId: String
        let timeAgo: String
    }
    
    let demoRecentItems: [RecentItem] = [
        .init(icon: "doc.text", filename: "report.pdf", binId: "abc123", timeAgo: "2小时前"),
        .init(icon: "doc.zipper", filename: "archive.zip", binId: "def456", timeAgo: "昨天"),
    ]
}
```

- 拖拽使用 `.onDrop(of: [.fileURL])` modifier
- 选择文件使用 `NSOpenPanel` (通过 `NSViewRepresentable` 或 AppKit bridge)
- 文件图标根据扩展名映射 SF Symbol
- 文件大小用 `ByteCountFormatter`
- 模拟数据即可（Phase 2 暂不连接真实 FilebinAPI）

---

## Task 7: HistoryView.swift — 完整历史 Tab

### 布局结构

```
┌──────────────────────────────────┐
│ 🔍 [搜索 bin ID 或文件名]  [◻全选] │
├──────────────────────────────────┤
│ ☐ 📄 report.pdf + 1      有效 ▶  │  ← 点击展开
│ ☐ 🗜️ archive.zip         有效 ▶  │
│ ☐ 🖼️ photo.png          即将过期 ▶│  ← 黄色标签
│ ☐ 📋 meeting-notes.md   已过期 ▶ │  ← 灰色、半透明
├──────────────────────────────────┤
│ 已选择 2 项     [取消] [🗑️删除选中] │  ← 仅选中时显示
└──────────────────────────────────┘
```

### 展开态

```
☐ 📄 report.pdf + 1 文件     有效 ▼  ← 展开
   ┌ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ┐
   │ Bin ID: abc123def456       │
   │ 创建: 2026-06-08  14:07    │
   │ 到期: 2026-06-15（7天后）   │
   │ 文件数: 2                  │
   │                             │
   │ 📄 report.pdf   182 KB [⬇️][✕]│
   │ 🖼️ screenshot  2.4 MB [⬇️][✕]│
   │                             │
   │ [⬇️下载全部ZIP] [🌐打开] [🗑️删除]│
   └ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ┘
```

### 代码要求

```swift
struct HistoryView: View {
    @State private var searchText: String = ""
    @State private var selectedItems: Set<UUID> = []
    @State private var expandedItem: UUID?
    
    // 模拟历史数据
    struct HistoryItem: Identifiable {
        let id = UUID()
        let icon: String
        let title: String
        let binId: String
        let timeAgo: String
        let fileCount: Int
        let totalSize: String
        let expiryStatus: ExpiryStatus
        let files: [FileInfo]
    }
    
    enum ExpiryStatus {
        case active(daysLeft: Int)
        case expiring(hoursLeft: Int)
        case expired
    }
    
    struct FileInfo: Identifiable {
        let id = UUID()
        let icon: String
        let name: String
        let size: String
    }
}
```

### 功能

- 搜索过滤（按 bin ID 和文件名搜索）
- 点击行展开/收起详情
- 复选框选择（全选/取消全选）
- 批量操作栏（计数 + 取消 + 删除选中）
- 删除时弹出确认（含选中项名称列表）
- 删除动画（淡出 + 滑出）
- 状态显示：
  - `.active`: 绿色"有效"标签
  - `.expiring`: 黄色"即将过期"标签
  - `.expired`: 灰色条 + "已过期"标签
- 展开态显示：
  - Bin 元数据（ID/创建/到期/文件数）
  - 文件列表（每个文件有下载/删除按钮）
  - 底部操作（下载全部ZIP / 浏览器打开 / 删除Bin）

---

## Task 8: SettingsView.swift — 完整设置 Tab

### 布局结构

```
┌──────────────────────────────────┐
│ 通用                              │
│ 开机自启                   ●────  │  ← Toggle
│ 上传完成通知               ●────  │
│ 自动复制链接               ●────  │
│                                  │
│ 快捷键                            │
│ 全局快捷键              [⌘⇧U]    │  ← 可点击录制
│                                  │
│ 下载                              │
│ 默认下载目录   [~/Downloads/] [浏览]│
│                                  │
│ 关于                              │
│       Filebin v1.0.0              │
│   macOS 原生文件传输工具           │
│   基于 Filebin API · macOS 14+    │
└──────────────────────────────────┘
```

### 代码要求

```swift
struct SettingsView: View {
    @State private var launchAtLogin = true
    @State private var showNotifications = true
    @State private var autoCopyLink = true
    @State private var shortcutDisplay = "⌘⇧U"
    @State private var isRecording = false
    @State private var downloadDir: String = "~/Downloads/Filebin"
}
```

- 每个 Toggle 使用 macOS 原生 `Toggle` 控件
- 快捷键录制器：
  - 点击按钮 → 进入录制态 → 监听键盘 → 显示组合键
  - 使用 `.onKeyPress` 或 NSApplication 级别监听
- 下载目录选择器：
  - 显示当前路径（可点）
  - "浏览"按钮 → NSOpenPanel 选择文件夹
- 设置值通过 `@AppStorage` 持久化（或连接 Persistence actor）

---

## Task 9: ContentView 打通

更新 ContentView 使其：
- 正确传递状态给三个子视图
- 监听上传引擎事件
- 历史记录变化时刷新列表

由于 Phase 2 尚未连接真实 API，所有数据使用 **模拟数据**。三个 View 保持独立，数据层连接留到 Phase 3。

---

## 开发流程

1. 使用 opencode 逐一实现三个 View
2. 用 `--model glass-fox/gpt-5.5` 作为编码模型
3. 每个 View 实现后 `swift build` 验证
4. 完成后 commit
