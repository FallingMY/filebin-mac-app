# Filebin macOS App — Phase 1 开发规格书

> 构建项目脚手架 + API 客户端 + 上传引擎 + 数据持久层

---

## 项目架构

```
filebin-mac-app/
├── Package.swift              ← SwiftPM 项目清单
├── Sources/
│   └── Filebin/
│       ├── App.swift          ← @main 入口 (MenuBarExtra)
│       ├── ContentView.swift  ← 主视图（分段控件：上传/历史/设置）
│       ├── Models/
│       │   ├── BinRecord.swift      ← 历史记录数据模型
│       │   ├── FileRecord.swift     ← 文件记录数据模型
│       │   └── AppSettings.swift    ← 设置数据模型
│       ├── Services/
│       │   ├── FilebinAPI.swift     ← Filebin REST API 客户端
│       │   ├── UploadEngine.swift   ← 上传队列引擎
│       │   └── Persistence.swift    ← JSON 持久层
│       └── Views/
│           ├── UploadView.swift     ← 上传 Tab（占位）
│           ├── HistoryView.swift    ← 历史 Tab（占位）
│           └── SettingsView.swift   ← 设置 Tab（占位）
└── doc/
    ├── tech-spec.md
    ├── plans/
    │   └── filebin-mac-plan.md
    └── phase1-spec.md              ← 本文件
```

---

## Task 1: 项目脚手架 + 应用入口

### Package.swift

- 产品名: `Filebin`
- 平台: `.macOS(.v14)`（必需，因为使用 MenuBarExtra）
- 产品类型: `.application(name: "Filebin", targets: ["Filebin"])` — 生成 .app bundle
- 依赖:
  - `https://github.com/soffes/HotKey` from "0.2.0"（全局快捷键）
- Targets:
  - `.executableTarget(name: "Filebin", dependencies: ["HotKey"])`
  - Swift Settings: 无特殊设置

### App.swift

完整的 @main 入口：

```swift
import SwiftUI

@main
struct FilebinApp: App {
    @State private var selectedTab: Tab = .upload
    
    enum Tab: String, CaseIterable {
        case upload = "上传"
        case history = "历史"
        case settings = "设置"
        
        var icon: String {
            switch self {
            case .upload: return "square.and.arrow.up"
            case .history: return "clock"
            case .settings: return "gearshape"
            }
        }
    }
    
    var body: some Scene {
        MenuBarExtra("Filebin", systemImage: "square.and.arrow.up") {
            ContentView(selectedTab: $selectedTab)
        }
        .menuBarExtraStyle(.window)
    }
}
```

### ContentView.swift

主视图容器，包含 macOS 原生分段控件：

- 使用 `Picker` 配合 `.segmented` 样式实现三段切换
- 三个 Tab 占位视图: `UploadView`, `HistoryView`, `SettingsView`
- 窗口固定宽度 420，高度自适应（最小 500）

```swift
import SwiftUI

struct ContentView: View {
    @Binding var selectedTab: FilebinApp.Tab
    
    var body: some View {
        VStack(spacing: 0) {
            Picker("Tab", selection: $selectedTab) {
                ForEach(FilebinApp.Tab.allCases, id: \.self) { tab in
                    Label(tab.rawValue, systemImage: tab.icon).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            
            Divider()
            
            Group {
                switch selectedTab {
                case .upload:
                    UploadView()
                case .history:
                    HistoryView()
                case .settings:
                    SettingsView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(width: 420, minHeight: 500)
    }
}
```

---

## Task 2: 数据模型

### Models/FileRecord.swift

```swift
import Foundation

struct FileRecord: Codable, Identifiable {
    let id: UUID
    let filename: String
    let fileSize: Int64
    let sha256: String?
    let mimeType: String?
    let uploadedAt: Date
    var status: FileStatus
    
    enum FileStatus: String, Codable {
        case queued
        case uploading
        case completed
        case failed
    }
}
```

### Models/BinRecord.swift

```swift
import Foundation

struct BinRecord: Codable, Identifiable {
    let id: UUID
    let binId: String
    let binUrl: URL
    let expiredAt: Date
    var files: [FileRecord]
    let createdAt: Date
    var note: String
    
    var isExpired: Bool {
        expiredAt < Date()
    }
    
    var daysUntilExpiry: Int? {
        if isExpired { return nil }
        return Calendar.current.dateComponents([.day], from: Date(), to: expiredAt).day
    }
}
```

### Models/AppSettings.swift

```swift
import Foundation

struct AppSettings: Codable {
    var launchAtLogin: Bool = true
    var showNotifications: Bool = true
    var autoCopyLink: Bool = true
    var globalShortcut: ShortcutConfig = ShortcutConfig()
    var downloadDirectory: String? = nil
    var maxConcurrentUploads: Int = 2
    var maxRetries: Int = 3
    
    struct ShortcutConfig: Codable {
        var key: String = "u"
        var modifiers: [String] = ["command", "shift"]
    }
}
```

---

## Task 3: FilebinAPI 客户端

### Services/FilebinAPI.swift

完整实现 Filebin REST API 客户端：

```swift
import Foundation

actor FilebinAPI {
    static let baseURL = URL(string: "https://filebin.net")!
    
    enum APIError: Error, LocalizedError {
        case invalidResponse
        case httpError(Int, String)
        case binLocked
        case storageFull
        case fileNotFound
        case networkError(Error)
        
        var errorDescription: String? { /* 本地化描述 */ }
    }
    
    /// 上传文件
    func upload(data: Data, filename: String, to bin: String? = nil) async throws -> (binId: String, response: UploadResponse)
    
    /// 下载文件（跟随 302 重定向）
    func download(from bin: String, filename: String) async throws -> (data: Data, mimeType: String)
    
    /// 查询 bin 元数据
    func queryBin(_ bin: String) async throws -> BinInfo
    
    /// 删除文件
    func deleteFile(in bin: String, filename: String) async throws
    
    /// 删除整个 bin
    func deleteBin(_ bin: String) async throws
    
    /// 下载整个 bin 存档
    func downloadArchive(bin: String, format: ArchiveFormat = .zip) async throws -> Data
}

enum ArchiveFormat: String {
    case zip, tar
}

struct UploadResponse: Codable {
    let bin: BinMeta
    let file: FileMeta
}

struct BinMeta: Codable {
    let id: String
    let readonly: Bool
    let bytes: Int
    let bytesReadable: String
    let files: Int
    let updatedAt: String
    let createdAt: String
    let expiredAt: String
}

struct FileMeta: Codable {
    let filename: String
    let contentType: String
    let bytes: Int
    let bytesReadable: String
    let md5: String?
    let sha256: String?
    let updatedAt: String
    let createdAt: String
}

struct BinInfo: Codable {
    let bin: BinDetail
    
    struct BinDetail: Codable {
        let id: String
        let readonly: Bool
        let bytes: Int
        let bytesReadable: String
        let files: Int
        let updatedAt: String
        let createdAt: String
        let expiredAt: String
    }
}
```

**实现要点：**
- 使用 `actor` 保证线程安全
- 上传时计算 SHA256 并设置 `Content-SHA256` header
- 下载时 `URLSession` 自动跟随 302 重定向
- 响应 JSON 使用 `convertFromSnakeCase` keyDecodingStrategy
- 错误处理：根据 HTTP 状态码映射到 `APIError`

---

## Task 4: 上传引擎

### Services/UploadEngine.swift

```swift
import Foundation

actor UploadEngine {
    private let api = FilebinAPI()
    private var queue: [UploadTask] = []
    private var activeCount = 0
    private let maxConcurrent: Int
    private let maxRetries: Int
    
    struct UploadTask: Identifiable {
        let id: UUID
        let fileURL: URL
        let filename: String
        let data: Data
        var retryCount: Int
        var status: TaskStatus
    }
    
    enum TaskStatus {
        case queued
        case uploading(progress: Double)
        case completed(binId: String, binUrl: URL)
        case failed(error: String)
    }
    
    /// 添加文件到队列
    func enqueue(fileURL: URL) async
    
    /// 批量添加
    func enqueue(files: [URL]) async
    
    /// 取消某个任务
    func cancel(taskId: UUID) async
    
    /// 清空队列
    func cancelAll() async
}
```

**实现要点：**
- 并发控制：同时最大活跃数 = `maxConcurrent`（默认 2）
- FIFO 队列
- 失败自动重试：最多 `maxRetries` 次（默认 3）
- 进度回调通过 `@Published` 或 `AsyncStream`
- 上传完成自动生成随机 bin ID（如 API 不指定 bin 名）
- 上传成功后返回 bin URL

---

## Task 5: JSON 持久层

### Services/Persistence.swift

```swift
import Foundation

actor Persistence {
    private let fileManager = FileManager.default
    
    private var appSupportDir: URL {
        // ~/Library/Application Support/com.filebin.app/
    }
    
    private var historyDir: URL {
        appSupportDir.appendingPathComponent("history")
    }
    
    private var settingsURL: URL {
        appSupportDir.appendingPathComponent("settings.json")
    }
    
    // MARK: - History
    
    /// 保存一条 bin 记录
    func saveRecord(_ record: BinRecord) async throws
    
    /// 加载所有历史记录（从所有日期分片）
    func loadHistory() async throws -> [BinRecord]
    
    /// 删除记录（标记删除或移除文件）
    func deleteRecord(id: UUID) async throws
    
    /// 删除过期记录（下次启动时清理灰色项）
    func cleanExpired() async throws
    
    // MARK: - Settings
    
    /// 加载设置
    func loadSettings() async throws -> AppSettings
    
    /// 保存设置
    func saveSettings(_ settings: AppSettings) async throws
    
    // MARK: - Helper
    
    /// 获取今天的分片文件路径
    private func todayHistoryURL() -> URL {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withFullDate]
        let dateStr = formatter.string(from: Date())
        return historyDir.appendingPathComponent("\(dateStr).json")
    }
}
```

**实现要点：**
- 按日期分片存储：`history/2026-06-08.json`
- 每个分片文件是一个 `[BinRecord]` JSON 数组
- 读取时合并所有分片，按 `createdAt` 降序排列
- 写入时只写当天分片（不分锁全库）
- 设置文件 `settings.json` 单文件存储

---

## 开发流程

1. 在项目根目录执行 `swift package init --type executable` 创建脚手架
2. 删除自动生成的 `main.swift`，改为 `App.swift`
3. 按 Task 1→5 顺序实现各文件
4. 使用 Xcode 16 打开 Package.swift 验证构建
