import Foundation
import SwiftUI

@main
struct FilebinApp: App {
    @State private var selectedTab: Tab = .upload

    enum Tab: String, CaseIterable, Hashable {
        case upload = "上传"
        case history = "历史"
        case settings = "设置"

        var icon: String {
            switch self {
            case .upload:
                "square.and.arrow.up"
            case .history:
                "clock"
            case .settings:
                "gearshape"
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
