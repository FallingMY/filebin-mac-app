import Foundation

actor Persistence {
    private let fileManager = FileManager.default
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    init() {
        self.encoder = JSONEncoder()
        self.encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        self.encoder.dateEncodingStrategy = .iso8601

        self.decoder = JSONDecoder()
        self.decoder.dateDecodingStrategy = .iso8601
    }

    private var appSupportDir: URL {
        fileManager.homeDirectoryForCurrentUser
            .appending(path: "Library")
            .appending(path: "Application Support")
            .appending(path: "com.filebin.app")
    }

    private var historyDir: URL {
        appSupportDir.appending(path: "history")
    }

    private var settingsURL: URL {
        appSupportDir.appending(path: "settings.json")
    }

    func saveRecord(_ record: BinRecord) async throws {
        try ensureDirectoriesExist()
        let url = todayHistoryURL()
        var records = try loadRecords(from: url)

        if let index = records.firstIndex(where: { $0.id == record.id }) {
            records[index] = record
        } else {
            records.append(record)
        }

        try write(records, to: url)
    }

    func loadHistory() async throws -> [BinRecord] {
        try ensureDirectoriesExist()
        let files = try fileManager.contentsOfDirectory(at: historyDir, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "json" }

        var records: [BinRecord] = []
        for file in files {
            records.append(contentsOf: try loadRecords(from: file))
        }

        return records.sorted { $0.createdAt > $1.createdAt }
    }

    func deleteRecord(id: UUID) async throws {
        try ensureDirectoriesExist()
        let files = try fileManager.contentsOfDirectory(at: historyDir, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "json" }

        for file in files {
            var records = try loadRecords(from: file)
            let originalCount = records.count
            records.removeAll { $0.id == id }

            if records.count != originalCount {
                try write(records, to: file)
            }
        }
    }

    func cleanExpired() async throws {
        try ensureDirectoriesExist()
        let files = try fileManager.contentsOfDirectory(at: historyDir, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "json" }

        for file in files {
            let records = try loadRecords(from: file).filter { !$0.isExpired }
            try write(records, to: file)
        }
    }

    func loadSettings() async throws -> AppSettings {
        try ensureDirectoriesExist()
        guard fileManager.fileExists(atPath: settingsURL.path) else {
            return AppSettings()
        }

        let data = try Data(contentsOf: settingsURL)
        return try decoder.decode(AppSettings.self, from: data)
    }

    func saveSettings(_ settings: AppSettings) async throws {
        try ensureDirectoriesExist()
        let data = try encoder.encode(settings)
        try data.write(to: settingsURL, options: .atomic)
    }

    private func todayHistoryURL() -> URL {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withFullDate]
        let dateString = formatter.string(from: Date())
        return historyDir.appending(path: "\(dateString).json")
    }

    private func ensureDirectoriesExist() throws {
        try fileManager.createDirectory(at: historyDir, withIntermediateDirectories: true)
    }

    private func loadRecords(from url: URL) throws -> [BinRecord] {
        guard fileManager.fileExists(atPath: url.path) else { return [] }
        let data = try Data(contentsOf: url)
        guard !data.isEmpty else { return [] }
        return try decoder.decode([BinRecord].self, from: data)
    }

    private func write(_ records: [BinRecord], to url: URL) throws {
        let data = try encoder.encode(records)
        try data.write(to: url, options: .atomic)
    }
}
