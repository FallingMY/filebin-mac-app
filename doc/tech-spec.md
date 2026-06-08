# Filebin App — 技术规格参考

## 1. API 端点汇总

基于 Filebin OpenAPI 3.0 规范 (https://filebin.net/api.yaml)

### 上传

```
POST /{bin}/{filename}
```
- Body: 二进制文件内容
- Header 可选: `Content-SHA256` (hex)、`Content-MD5` (base64)
- 201: 成功，返回 JSON（bin + file 对象）
- 405: bin 已锁定/过期/删除
- 507: 存储上限

### 下载

```
GET /{bin}/{filename}
```
- 302 → 跳转到 S3 预签名 URL（1 分钟内过期）
- 必须用 `-L` 或自动跟随重定向
- 404: 文件不存在/已过期

### 查询 bin

```
GET /{bin}
```
- Header: `Accept: application/json`
- 返回 bin 元数据（文件列表、大小、时间戳、过期时间）

### 删除文件

```
DELETE /{bin}/{filename}
```
- 200: 标记删除成功

### 删除整个 bin

```
DELETE /{bin}
```

### 存档下载

```
GET /archive/{bin}/zip
GET /archive/{bin}/tar
```
- 直接返回文件（`Content-Disposition: attachment`），无 interstitial 页面
- 推荐用于自动化下载

---

## 2. 上传响应 JSON 结构

```json
{
  "bin": {
    "id": "abc123def456",
    "readonly": false,
    "bytes": 18236,
    "bytes_readable": "18 kB",
    "files": 1,
    "updated_at": "2026-06-08T05:55:15.866471Z",
    "created_at": "2026-06-08T05:55:15.826465Z",
    "expired_at": "2026-06-15T05:55:15.86647Z"
  },
  "file": {
    "filename": "report.pdf",
    "content-type": "application/pdf",
    "bytes": 18236,
    "bytes_readable": "18 kB",
    "md5": "gsSM68JmNbn4IZVz51nISA==",
    "sha256": "5f35a96807f5d3590481e4e793f4addceb26f9d18782baf310233da86bd549d5",
    "updated_at": "2026-06-08T05:55:15.864041Z",
    "created_at": "2026-06-08T05:55:15.864041Z"
  }
}
```

关键字段：
- `bin.expired_at` — bin 过期时间，用于过期追踪
- `file.sha256` — 文件校验和，用于完整性验证

---

## 3. Swift 实现参考

### URLSession 上传（带 SHA256）

```swift
import Foundation
import CryptoKit

func uploadFile(
    data: Data,
    to bin: String,
    filename: String,
    baseURL: URL = URL(string: "https://filebin.net")!
) async throws -> (Int, Data) {
    let url = baseURL.appendingPathComponent(bin).appendingPathComponent(filename)
    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    request.httpBody = data
    
    // SHA256 校验头
    let hash = SHA256.hash(data: data)
    let hashHex = hash.compactMap { String(format: "%02x", $0) }.joined()
    request.setValue(hashHex, forHTTPHeaderField: "Content-SHA256")
    
    let (responseData, response) = try await URLSession.shared.data(for: request)
    let httpResponse = response as! HTTPURLResponse
    return (httpResponse.statusCode, responseData)
}
```

### 解析 bin 过期时间

```swift
struct BinInfo: Codable {
    struct Bin: Codable {
        let id: String
        let expiredAt: String  // ISO 8601
        // ...
    }
    let bin: Bin
}

func parseExpiry(from data: Data) -> Date? {
    let decoder = JSONDecoder()
    decoder.keyDecodingStrategy = .convertFromSnakeCase
    guard let info = try? decoder.decode(BinInfo.self, from: data) else { return nil }
    return ISO8601DateFormatter().date(from: info.bin.expiredAt)
}
```

### HotKey 注册示例

```swift
import HotKey

class AppDelegate {
    let hotKey = HotKey(key: .u, modifiers: [.command, .shift])
    
    func setup() {
        hotKey.keyDownHandler = { [weak self] in
            self?.togglePopover()
        }
    }
}
```

### Menu Bar App 模板入口

```swift
import SwiftUI

@main
struct FilebinApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    
    var body: some Scene {
        Settings {
            SettingsView()
        }
    }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    private var popover: NSPopover!
    private var statusItem: NSStatusItem!
    
    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.image = NSImage(systemSymbolName: "square.and.arrow.up", accessibilityDescription: "Filebin")
        
        popover = NSPopover()
        popover.contentViewController = NSHostingController(rootView: ContentView())
        
        statusItem.button?.action = #selector(togglePopover)
    }
    
    @objc func togglePopover() {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        }
    }
}
```

---

## 4. JSON 分片存储实现思路

```
~/Library/Application Support/com.filebin.app/
├── history/
│   ├── 2026-06-08.json   ← 今天的记录
│   └── ...
└── settings.json
```

读取逻辑：
```swift
func loadHistory() -> [BinRecord] {
    let fm = FileManager.default
    let historyDir = appSupportDir.appendingPathComponent("history")
    guard let files = try? fm.contentsOfDirectory(at: historyDir, ...) else { return [] }
    return files.flatMap { url in
        guard let data = try? Data(contentsOf: url),
              let records = try? JSONDecoder().decode([BinRecord].self, from: data)
        else { return [] }
        return records
    }
    .sorted { $0.createdAt > $1.createdAt }
}
```

写入：今天的数据写今天的分片文件，不锁全库。

---

## 5. macOS 14+ (Sonoma) 特性利用建议

| 特性 | 用途 |
|------|------|
| **SwiftUI `@Observable`** （替代 ObservableObject） | 简化 BinRecord 列表双向绑定 |
| **TipKit** | 首次运行提示"拖拽文件到此上传" |
| **`MenuBarExtra`**（SwiftUI 原生） | 原生菜单栏支持，不再需要 AppKit bridge |
| **`Window` + `.openWindow`** | 主窗口管理 |
| **`Link` API** | 点击 bin 链接时用系统浏览器打开 |

> **重点推荐**：macOS 14+ 的 `MenuBarExtra` 让菜单栏应用可以用纯 SwiftUI 实现，不需要 `NSStatusItem` + `NSPopover` 的手动管理。

```swift
@main
struct FilebinApp: App {
    var body: some Scene {
        MenuBarExtra("Filebin", systemImage: "square.and.arrow.up") {
            ContentView()
        }
        .menuBarExtraStyle(.window)
        
        Window("历史记录", id: "history") {
            HistoryView()
        }
    }
}
```
