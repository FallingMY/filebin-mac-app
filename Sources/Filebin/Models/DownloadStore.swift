import Foundation

@MainActor
@Observable
final class DownloadStore {
    private let persistence = Persistence()

    var records: [DownloadRecord] = []
    var currentURL: String = ""
    var currentState: DownloadState = .idle

    enum DownloadState: Sendable {
        case idle
        case parsing
        case parsed(BinInfo)
        case error(String)
    }

    func loadFromDisk() async {
        let binRecords = (try? await persistence.loadHistory()) ?? []
        records = binRecords.map { DownloadRecord(binRecord: $0) }
    }

    func addRecord(binId: String, fileCount: Int, totalBytes: Int64, destination: String) {
        let record = DownloadRecord(
            id: UUID(),
            binId: binId,
            binUrl: URL(string: "https://filebin.net/\(binId)")!,
            downloadedAt: Date(),
            fileCount: fileCount,
            totalBytes: totalBytes,
            totalSize: ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file),
            destination: destination
        )
        records.insert(record, at: 0)
        Task { try? await persistence.saveRecord(record.toBinRecord()) }
    }

    func deleteRecord(id: UUID) {
        records.removeAll { $0.id == id }
        Task { try? await persistence.deleteRecord(id: id) }
    }

    struct DownloadRecord: Identifiable, Sendable {
        let id: UUID
        let binId: String
        let binUrl: URL
        let downloadedAt: Date
        let fileCount: Int
        let totalBytes: Int64
        let totalSize: String
        let destination: String

        var timeAgo: String {
            let interval = Date().timeIntervalSince(downloadedAt)
            if interval < 60 { return "刚刚" }
            if interval < 3600 { return "\(Int(interval / 60))分钟前" }
            if interval < 86400 { return "\(Int(interval / 3600))小时前" }
            return "\(Int(interval / 86400))天前"
        }

        init(id: UUID, binId: String, binUrl: URL, downloadedAt: Date,
             fileCount: Int, totalBytes: Int64, totalSize: String, destination: String) {
            self.id = id
            self.binId = binId
            self.binUrl = binUrl
            self.downloadedAt = downloadedAt
            self.fileCount = fileCount
            self.totalBytes = totalBytes
            self.totalSize = totalSize
            self.destination = destination
        }

        init(binRecord: BinRecord) {
            self.id = binRecord.id
            self.binId = binRecord.binId
            self.binUrl = binRecord.binUrl
            self.downloadedAt = binRecord.createdAt
            self.fileCount = binRecord.files.count
            self.totalBytes = binRecord.files.reduce(0) { $0 + $1.fileSize }
            self.totalSize = ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file)
            self.destination = ""
        }

        func toBinRecord() -> BinRecord {
            BinRecord(
                id: id, binId: binId, binUrl: binUrl,
                expiredAt: Date().addingTimeInterval(7 * 86400),
                files: [], createdAt: downloadedAt, note: ""
            )
        }
    }
}
