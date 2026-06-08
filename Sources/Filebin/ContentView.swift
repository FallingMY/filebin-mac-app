import Foundation
import SwiftUI

struct ContentView: View {
    @Binding var selectedTab: FilebinApp.Tab
    var uploadQueue: UploadQueue
    var historyStore: HistoryStore
    var downloadStore: DownloadStore

    var body: some View {
        VStack(spacing: 0) {
            Picker("", selection: $selectedTab) {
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
                    UploadView(uploadQueue: uploadQueue, historyStore: historyStore) {
                        selectedTab = .history
                    }
                case .download:
                    DownloadView(downloadStore: downloadStore)
                case .history:
                    HistoryView(
                        historyStore: historyStore,
                        onSwitchToDownload: { binId in
                            downloadStore.currentURL = "https://filebin.net/\(binId)"
                            downloadStore.currentState = .idle
                            selectedTab = .download
                        }
                    )
                case .settings:
                    SettingsView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(width: 440)
        .frame(minHeight: 520)
    }
}
