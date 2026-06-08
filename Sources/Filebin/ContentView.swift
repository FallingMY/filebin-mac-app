import Foundation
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
        .frame(width: 420)
        .frame(minHeight: 500)
    }
}
