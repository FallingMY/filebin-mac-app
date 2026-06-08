import AppKit
import SwiftUI

@main
struct FilebinApp: App {
    @State private var selectedTab: Tab = .upload
    @State private var historyLoaded = false
    @State private var downloadLoaded = false
    private var uploadQueue = UploadQueue()
    private var historyStore = HistoryStore()
    private var downloadStore = DownloadStore()

    enum Tab: String, CaseIterable, Hashable {
        case upload = "上传"
        case download = "下载"
        case history = "历史"
        case settings = "设置"

        var icon: String {
            switch self {
            case .upload: "square.and.arrow.up"
            case .download: "arrow.down.doc"
            case .history: "clock"
            case .settings: "gearshape"
            }
        }
    }

    init() {
        DispatchQueue.main.async {
            NSApp.setActivationPolicy(.accessory)
        }
    }

    var body: some Scene {
        Window("Filebin", id: "main") {
            ContentView(
                selectedTab: $selectedTab,
                uploadQueue: uploadQueue,
                historyStore: historyStore,
                downloadStore: downloadStore
            )
            .onAppear {
                if !historyLoaded {
                    historyLoaded = true
                    Task { await historyStore.loadFromDisk() }
                }
                if !downloadLoaded {
                    downloadLoaded = true
                    Task { await downloadStore.loadFromDisk() }
                }
            }
        }
        .windowResizability(.contentSize)
        .defaultSize(width: 440, height: 600)

        // 菜单栏
        MenuBarExtra("Filebin", systemImage: "square.and.arrow.up") {
            CompactUploadView(uploadQueue: uploadQueue, historyStore: historyStore)

            // 右键菜单处理器（不可见）
            StatusItemRightClickHandler(
                onShowWindow: { openMainWindow() },
                onQuit: { NSApp.terminate(nil) }
            )
            .frame(width: 0, height: 0)
        }
        .menuBarExtraStyle(.window)
    }

    private func openMainWindow() {
        // 查找并显示主窗口
        if let window = NSApp.windows.first(where: { $0.title == "Filebin" && !$0.isFloatingPanel }) {
            window.makeKeyAndOrderFront(nil)
            window.orderFrontRegardless()
        }
    }
}
