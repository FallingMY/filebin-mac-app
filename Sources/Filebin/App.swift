import Foundation
import SwiftUI

@main
struct FilebinApp: App {
    init() {
        DispatchQueue.main.async {
            NSApp.setActivationPolicy(.regular)
        }
    }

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

    var body: some Scene {
        Window("Filebin", id: "main") {
            ContentView(
                selectedTab: $selectedTab,
                uploadQueue: uploadQueue,
                historyStore: historyStore,
                downloadStore: downloadStore
            )
            .onAppear {
                // 激活窗口焦点
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    NSApp.activate(ignoringOtherApps: true)
                }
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

        MenuBarExtra("Filebin", systemImage: "square.and.arrow.up") {
            CompactUploadView(uploadQueue: uploadQueue, historyStore: historyStore)
        }
        .menuBarExtraStyle(.window)
    }
}
