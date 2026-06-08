import Foundation

struct FileRecord: Codable, Identifiable, Sendable {
    let id: UUID
    let filename: String
    let fileSize: Int64
    let sha256: String?
    let mimeType: String?
    let uploadedAt: Date
    var status: FileStatus

    enum FileStatus: String, Codable, Sendable {
        case queued
        case uploading
        case completed
        case failed
    }
}
