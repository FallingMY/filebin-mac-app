import Foundation

struct AppSettings: Codable, Sendable {
    var launchAtLogin: Bool = true
    var showNotifications: Bool = true
    var autoCopyLink: Bool = true
    var globalShortcut: ShortcutConfig = ShortcutConfig()
    var downloadDirectory: String? = nil
    var maxConcurrentUploads: Int = 2
    var maxRetries: Int = 3

    struct ShortcutConfig: Codable, Sendable {
        var key: String = "u"
        var modifiers: [String] = ["command", "shift"]
    }
}
