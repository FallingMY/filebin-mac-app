import Foundation

@MainActor
@Observable
final class HistoryStore {
    private let persistence = Persistence()

    var records: [HistoryRecord] = []

    // MARK: - Disk I/O

    /// 从磁盘加载所有历史记录（异步）
    func loadFromDisk() async {
        let binRecords = (try? await persistence.loadHistory()) ?? []
        records = binRecords.map { HistoryRecord(binRecord: $0) }
    }

    /// 添加一条新记录（内存 + 磁盘）
    func addRecord(binId: String, files: [(name: String, size: Int64)]) {
        let fileItems = files.map { (name, size) -> FileItem in
            let icon = Self.iconForFile(name)
            let formattedSize = ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
            return FileItem(id: UUID(), icon: icon, name: name, size: formattedSize)
        }

        let totalBytes = files.reduce(0) { $0 + $1.size }
        let totalSize = ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file)
        let title = files.first?.name ?? "未知文件"

        let record = HistoryRecord(
            id: UUID(),
            icon: fileItems.first?.icon ?? "doc",
            title: title,
            binId: binId,
            binUrl: URL(string: "https://filebin.net/\(binId)")!,
            createdAt: Date(),
            expiresAt: Date().addingTimeInterval(7 * 86400),
            totalSize: totalSize,
            fileCount: files.count,
            files: fileItems
        )

        records.insert(record, at: 0)

        // 持久化到磁盘
        Task {
            try? await persistence.saveRecord(record.toBinRecord())
        }
    }

    /// 删除记录（内存 + 磁盘）
    func deleteRecord(id: UUID) {
        records.removeAll { $0.id == id }
        Task {
            try? await persistence.deleteRecord(id: id)
        }
    }

    /// 批量删除
    func deleteRecords(ids: Set<UUID>) {
        records.removeAll { ids.contains($0.id) }
        Task {
            for id in ids {
                try? await persistence.deleteRecord(id: id)
            }
        }
    }

    var recentRecords: [HistoryRecord] {
        Array(records.prefix(3))
    }

    // MARK: - Icon mapping

    private static func iconForFile(_ filename: String) -> String {
        let ext = (filename as NSString).pathExtension.lowercased()
        switch ext {
        case "pdf": return "doc.text"
        case "zip", "tar", "gz", "rar", "7z": return "doc.zipper"
        case "png", "jpg", "jpeg", "gif", "webp", "heic": return "photo"
        case "mp4", "mov", "avi", "mkv": return "video"
        case "mp3", "wav", "flac", "aac": return "music.note"
        case "md", "txt", "rtf": return "doc.text"
        case "json", "yaml", "yml", "xml": return "chevron.left.forwardslash.chevron.right"
        case "swift", "py", "js", "ts", "rs", "go": return "curlybraces"
        default: return "doc"
        }
    }
}

// MARK: - HistoryRecord

extension HistoryStore {
    struct HistoryRecord: Identifiable, Sendable {
        let id: UUID
        let icon: String
        let title: String
        let binId: String
        let binUrl: URL
        let createdAt: Date
        let expiresAt: Date
        let totalSize: String
        let fileCount: Int
        let files: [FileItem]

        var timeAgo: String {
            let interval = Date().timeIntervalSince(createdAt)
            if interval < 60 { return "刚刚" }
            if interval < 3600 {
                return "\(Int(interval / 60))分钟前"
            } else if interval < 86400 {
                return "\(Int(interval / 3600))小时前"
            } else {
                return "\(Int(interval / 86400))天前"
            }
        }

        var expiresAtText: String {
            let interval = expiresAt.timeIntervalSince(Date())
            if interval <= 0 { return "已过期" }
            let days = Int(interval / 86400)
            return "\(days)天后过期"
        }

        var expiryStatus: ExpiryStatus {
            let interval = expiresAt.timeIntervalSince(Date())
            if interval <= 0 { return .expired }
            if interval < 86400 { return .expiring(hoursLeft: Int(interval / 3600)) }
            return .active(daysLeft: Int(interval / 86400))
        }

        enum ExpiryStatus {
            case active(daysLeft: Int)
            case expiring(hoursLeft: Int)
            case expired

            var isExpired: Bool {
                if case .expired = self { return true }
                return false
            }
        }

        // 成员初始化（新建记录用）
        init(id: UUID, icon: String, title: String, binId: String, binUrl: URL,
             createdAt: Date, expiresAt: Date, totalSize: String,
             fileCount: Int, files: [FileItem]) {
            self.id = id
            self.icon = icon
            self.title = title
            self.binId = binId
            self.binUrl = binUrl
            self.createdAt = createdAt
            self.expiresAt = expiresAt
            self.totalSize = totalSize
            self.fileCount = fileCount
            self.files = files
        }

        // 从 BinRecord 转换（磁盘→内存）
        init(binRecord: BinRecord) {
            self.id = binRecord.id
            self.icon = binRecord.files.first.map { Self.iconForFile($0.filename) } ?? "doc"
            self.title = binRecord.files.first?.filename ?? "未知"
            self.binId = binRecord.binId
            self.binUrl = binRecord.binUrl
            self.createdAt = binRecord.createdAt
            self.expiresAt = binRecord.expiredAt
            self.fileCount = binRecord.files.count

            let totalBytes = binRecord.files.reduce(0) { $0 + $1.fileSize }
            self.totalSize = ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file)

            self.files = binRecord.files.map { file in
                FileItem(
                    id: file.id,
                    icon: Self.iconForFile(file.filename),
                    name: file.filename,
                    size: ByteCountFormatter.string(fromByteCount: file.fileSize, countStyle: .file)
                )
            }
        }

        // 转换为 BinRecord（内存→磁盘）
        func toBinRecord() -> BinRecord {
            BinRecord(
                id: id,
                binId: binId,
                binUrl: binUrl,
                expiredAt: expiresAt,
                files: files.map { file in
                    let size: Int64 = {
                        // 从格式化字符串解析回字节数（粗略）
                        let clean = file.size.replacingOccurrences(of: ",", with: ".")
                        if clean.hasSuffix(" KB") {
                            let val = Double(clean.dropLast(3)) ?? 0
                            return Int64(val * 1024)
                        }
                        if clean.hasSuffix(" MB") {
                            let val = Double(clean.dropLast(3)) ?? 0
                            return Int64(val * 1024 * 1024)
                        }
                        if clean.hasSuffix(" GB") {
                            let val = Double(clean.dropLast(3)) ?? 0
                            return Int64(val * 1024 * 1024 * 1024)
                        }
                        return Int64(clean) ?? 0
                    }()
                    return FileRecord(
                        id: file.id,
                        filename: file.name,
                        fileSize: size,
                        sha256: nil,
                        mimeType: nil,
                        uploadedAt: Date(),
                        status: .completed
                    )
                },
                createdAt: createdAt,
                note: ""
            )
        }

        static func iconForFile(_ filename: String) -> String {
            let ext = (filename as NSString).pathExtension.lowercased()
            switch ext {
            case "pdf": return "doc.text"
            case "zip", "tar", "gz", "rar", "7z": return "doc.zipper"
            case "png", "jpg", "jpeg", "gif", "webp", "heic": return "photo"
            case "mp4", "mov", "avi", "mkv": return "video"
            case "mp3", "wav", "flac", "aac": return "music.note"
            case "md", "txt", "rtf": return "doc.text"
            case "json", "yaml", "yml", "xml": return "chevron.left.forwardslash.chevron.right"
            case "swift", "py", "js", "ts", "rs", "go": return "curlybraces"
            default: return "doc"
            }
        }
    }

    struct FileItem: Identifiable, Sendable {
        let id: UUID
        let icon: String
        let name: String
        let size: String
    }
}
