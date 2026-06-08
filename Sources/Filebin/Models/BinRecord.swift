import Foundation

struct BinRecord: Codable, Identifiable, Sendable {
    let id: UUID
    let binId: String
    let binUrl: URL
    let expiredAt: Date
    var files: [FileRecord]
    let createdAt: Date
    var note: String

    var isExpired: Bool {
        expiredAt < Date()
    }

    var daysUntilExpiry: Int? {
        if isExpired { return nil }
        return Calendar.current.dateComponents([.day], from: Date(), to: expiredAt).day
    }
}
