import AppKit
import Foundation
import UniformTypeIdentifiers

@Observable
final class UploadQueue {
    var stagedFiles: [StagedFile] = []
    var binName: String = ""
    var uploadState: UploadState = .idle
    var uploadedURL: String = ""
    var uploadProgress: Double = 0
    var uploadError: String? = nil

    enum UploadState: Sendable, Equatable {
        case idle
        case uploading
        case complete
        case failed(String)
    }

    struct StagedFile: Identifiable, Sendable {
        let id: UUID
        let url: URL
        let filename: String
        let size: Int64
        let icon: String

        init(url: URL) {
            self.id = UUID()
            self.url = url
            self.filename = url.lastPathComponent
            let resourceValues = try? url.resourceValues(forKeys: [.fileSizeKey])
            self.size = Int64(resourceValues?.fileSize ?? 0)
            self.icon = Self.iconForFile(url)
        }

        var sizeFormatted: String {
            let formatter = ByteCountFormatter()
            formatter.countStyle = .file
            return formatter.string(fromByteCount: size)
        }

        private static func iconForFile(_ url: URL) -> String {
            switch url.pathExtension.lowercased() {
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

    func addFiles(from urls: [URL]) {
        let files = urls.map { StagedFile(url: $0) }
        stagedFiles.insert(contentsOf: files, at: 0)
    }

    func removeFile(id: UUID) {
        stagedFiles.removeAll { $0.id == id }
    }

    func clearAll() {
        stagedFiles.removeAll()
        binName = ""
        uploadState = .idle
        uploadedURL = ""
        uploadProgress = 0
        uploadError = nil
    }

    func pasteFromClipboard() {
        let pasteboard = NSPasteboard.general
        guard let items = pasteboard.pasteboardItems else { return }

        var newURLs: [URL] = []
        let existingPaths = Set(stagedFiles.map { $0.url.path })
        for item in items {
            for type in item.types {
                if type == NSPasteboard.PasteboardType.fileURL,
                   let data = item.data(forType: NSPasteboard.PasteboardType.fileURL),
                   let url = URL(dataRepresentation: data, relativeTo: nil),
                   !existingPaths.contains(url.path) {
                    newURLs.append(url)
                }
            }
        }

        if !newURLs.isEmpty {
            addFiles(from: newURLs)
        }
    }
}
