import CryptoKit
import Foundation

actor FilebinAPI {
    static let baseURL = URL(string: "https://filebin.net")!

    private let session: URLSession
    private let decoder: JSONDecoder

    init() {
        self.decoder = JSONDecoder()
        self.session = URLSession.shared
    }

    enum APIError: Error, LocalizedError, Sendable {
        case invalidResponse
        case httpError(Int, String)
        case binLocked
        case storageFull
        case fileNotFound
        case networkError(String)

        var errorDescription: String? {
            switch self {
            case .invalidResponse:
                "Invalid server response."
            case let .httpError(statusCode, message):
                "HTTP \(statusCode): \(message)"
            case .binLocked:
                "The bin is locked."
            case .storageFull:
                "Filebin storage is full."
            case .fileNotFound:
                "The requested file was not found."
            case let .networkError(message):
                "Network error: \(message)"
            }
        }
    }

    func upload(data: Data, filename: String, to bin: String? = nil, progressHandler: (@Sendable (Double) -> Void)? = nil) async throws -> (binId: String, response: UploadResponse) {
        let binPath = bin ?? UUID().uuidString.lowercased()
        let url = Self.baseURL.appending(path: binPath).appending(path: filename)
        print("[FilebinAPI] POST \(url.absoluteString)")
        print("[FilebinAPI]   data size: \(data.count) bytes")
        print("[FilebinAPI]   SHA256: \(sha256Hex(for: data).prefix(16))...")

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = data
        request.setValue("application/octet-stream", forHTTPHeaderField: "Content-Type")

        let (responseData, response): (Data, HTTPURLResponse)
        if let progressHandler {
            (responseData, response) = try await performWithProgress(request, totalBytes: Int64(data.count), progressHandler: progressHandler)
        } else {
            (responseData, response) = try await perform(request)
        }
        try validate(response, data: responseData)

        do {
            let uploadResponse = try decoder.decode(UploadResponse.self, from: responseData)
            print("[FilebinAPI] ✅ 解码成功, bin.id=\(uploadResponse.bin.id), file=\(uploadResponse.file?.filename ?? "nil")")
            return (uploadResponse.bin.id, uploadResponse)
        } catch {
            let body = String(data: responseData, encoding: .utf8) ?? "无法解析响应"
            print("[FilebinAPI] ❌ 解码失败: \(error)")
            throw APIError.networkError("服务器返回异常: \(body)")
        }
    }

    func download(from bin: String, filename: String, progressHandler: (@Sendable (Double) -> Void)? = nil) async throws -> (data: Data, mimeType: String) {
        let encodedFilename = filename.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? filename
        let url = Self.baseURL.appending(path: bin).appending(path: encodedFilename)
        var request = URLRequest(url: url)
        request.httpMethod = "GET"

        let (data, response): (Data, HTTPURLResponse)
        if let progressHandler {
            (data, response) = try await performDownloadWithProgress(request, progressHandler: progressHandler)
        } else {
            (data, response) = try await perform(request)
        }
        try validate(response, data: data)
        return (data, response.value(forHTTPHeaderField: "Content-Type") ?? "application/octet-stream")
    }

    func queryBin(_ bin: String) async throws -> BinInfo {
        let url = Self.baseURL.appending(path: bin)
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let (data, response) = try await perform(request)
        try validate(response, data: data)

        do {
            return try decoder.decode(BinInfo.self, from: data)
        } catch {
            let body = String(data: data, encoding: .utf8) ?? ""
            print("[FilebinAPI] ❌ queryBin 解码失败: \(error)")
            print("[FilebinAPI]   JSON 前 800 字符: \(body.prefix(800))")
            throw APIError.networkError("解析失败: \(error.localizedDescription)")
        }
    }

    func deleteFile(in bin: String, filename: String) async throws {
        let encodedFilename = filename.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? filename
        let url = Self.baseURL.appending(path: bin).appending(path: encodedFilename)
        var request = URLRequest(url: url)
        request.httpMethod = "DELETE"

        let (data, response) = try await perform(request)
        try validate(response, data: data)
    }

    func deleteBin(_ bin: String) async throws {
        let url = Self.baseURL.appending(path: bin)
        var request = URLRequest(url: url)
        request.httpMethod = "DELETE"

        let (data, response) = try await perform(request)
        try validate(response, data: data)
    }

    func downloadArchive(bin: String, format: ArchiveFormat = .zip, progressHandler: (@Sendable (Double) -> Void)? = nil) async throws -> Data {
        let url = Self.baseURL.appending(path: "archive").appending(path: bin).appending(path: format.rawValue)
        var request = URLRequest(url: url)
        request.httpMethod = "GET"

        let (data, response): (Data, HTTPURLResponse)
        if let progressHandler {
            (data, response) = try await performDownloadWithProgress(request, progressHandler: progressHandler)
        } else {
            (data, response) = try await perform(request)
        }
        try validate(response, data: data)
        return data
    }

    private func performWithProgress(_ request: URLRequest, totalBytes: Int64, progressHandler: @escaping @Sendable (Double) -> Void) async throws -> (Data, HTTPURLResponse) {
        print("[FilebinAPI] → \(request.httpMethod ?? "GET") \(request.url?.absoluteString ?? "?") (with progress)")
        let delegate = ProgressDelegate(totalBytes: totalBytes, progressHandler: progressHandler)
        let session = URLSession(configuration: .default, delegate: delegate, delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }

        return try await withCheckedThrowingContinuation { continuation in
            let task = session.dataTask(with: request)
            delegate.continuation = continuation
            task.resume()
        }
    }

    private func performDownloadWithProgress(_ request: URLRequest, progressHandler: @escaping @Sendable (Double) -> Void) async throws -> (Data, HTTPURLResponse) {
        print("[FilebinAPI] ↓ \(request.httpMethod ?? "GET") \(request.url?.absoluteString ?? "?") (with progress)")
        let delegate = DownloadProgressDelegate(progressHandler: progressHandler)
        let session = URLSession(configuration: .default, delegate: delegate, delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }

        return try await withCheckedThrowingContinuation { continuation in
            let task = session.dataTask(with: request)
            delegate.continuation = continuation
            task.resume()
        }
    }

    private func perform(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        print("[FilebinAPI] → \(request.httpMethod ?? "GET") \(request.url?.absoluteString ?? "?")")
        do {
            let (data, response) = try await session.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse else {
                throw APIError.invalidResponse
            }
            print("[FilebinAPI] ← HTTP \(httpResponse.statusCode) (\(data.count) bytes)")
            if let body = String(data: data, encoding: .utf8), !body.isEmpty {
                print("[FilebinAPI]   body: \(body.prefix(800))")
            }
            return (data, httpResponse)
        } catch let error as APIError {
            throw error
        } catch {
            print("[FilebinAPI]   error: \(error.localizedDescription)")
            throw APIError.networkError(error.localizedDescription)
        }
    }

    private func validate(_ response: HTTPURLResponse, data: Data) throws {
        guard (200..<300).contains(response.statusCode) else {
            switch response.statusCode {
            case 404:
                throw APIError.fileNotFound
            case 423:
                throw APIError.binLocked
            case 507:
                throw APIError.storageFull
            default:
                let message = String(data: data, encoding: .utf8) ?? HTTPURLResponse.localizedString(forStatusCode: response.statusCode)
                throw APIError.httpError(response.statusCode, message)
            }
        }
    }

    private func sha256Hex(for data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}

// MARK: - Upload Progress Delegate

private final class ProgressDelegate: NSObject, @unchecked Sendable, URLSessionDataDelegate {
    private let totalBytes: Int64
    private let progressHandler: @Sendable (Double) -> Void
    var continuation: CheckedContinuation<(Data, HTTPURLResponse), Error>?
    private var responseData = Data()
    private var urlResponse: HTTPURLResponse?

    init(totalBytes: Int64, progressHandler: @escaping @Sendable (Double) -> Void) {
        self.totalBytes = totalBytes
        self.progressHandler = progressHandler
    }

    // MARK: - Task Delegate (progress)
    func urlSession(_ session: URLSession, task: URLSessionTask, didSendBodyData bytesSent: Int64, totalBytesSent: Int64, totalBytesExpectedToSend: Int64) {
        let expected = totalBytesExpectedToSend > 0 ? totalBytesExpectedToSend : totalBytes
        guard expected > 0 else { return }
        let progress = min(Double(totalBytesSent) / Double(expected), 1.0)
        progressHandler(progress)
        if totalBytesSent % 81920 == 0 {
            print("[FilebinAPI]   progress: \(Int(progress * 100))% (\(totalBytesSent)/\(expected) bytes)")
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let error {
            continuation?.resume(throwing: error)
        } else if let response = urlResponse {
            continuation?.resume(returning: (responseData, response))
        } else {
            continuation?.resume(throwing: URLError(.badServerResponse))
        }
        continuation = nil
    }

    // MARK: - Data Delegate (response)
    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse, completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
        urlResponse = response as? HTTPURLResponse
        completionHandler(.allow)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        responseData.append(data)
    }
}

// MARK: - Download Progress Delegate

private final class DownloadProgressDelegate: NSObject, @unchecked Sendable, URLSessionDataDelegate {
    private let progressHandler: @Sendable (Double) -> Void
    var continuation: CheckedContinuation<(Data, HTTPURLResponse), Error>?
    private var responseData = Data()
    private var expectedContentLength: Int64 = -1
    private var urlResponse: HTTPURLResponse?

    init(progressHandler: @escaping @Sendable (Double) -> Void) {
        self.progressHandler = progressHandler
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse, completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
        urlResponse = response as? HTTPURLResponse
        expectedContentLength = response.expectedContentLength
        print("[FilebinAPI]   expected: \(expectedContentLength) bytes")
        completionHandler(.allow)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        responseData.append(data)
        if expectedContentLength > 0 {
            let progress = min(Double(responseData.count) / Double(expectedContentLength), 1.0)
            progressHandler(progress)
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let error {
            continuation?.resume(throwing: error)
        } else if let response = urlResponse {
            continuation?.resume(returning: (responseData, response))
        } else {
            continuation?.resume(throwing: URLError(.badServerResponse))
        }
        continuation = nil
    }
}

enum ArchiveFormat: String, Sendable {
    case zip
    case tar
}

struct UploadResponse: Codable, Sendable {
    let bin: BinMeta
    let file: FileMeta?
}

struct BinMeta: Codable, Sendable {
    let id: String
    let readonly: Bool
    let bytes: Int
    let bytesReadable: String
    let files: Int
    let updatedAt: String
    let createdAt: String
    let expiredAt: String?
    let updatedAtRelative: String?
    let createdAtRelative: String?
    let expiredAtRelative: String?

    enum CodingKeys: String, CodingKey {
        case id, readonly, bytes, files
        case bytesReadable = "bytes_readable"
        case updatedAt = "updated_at"
        case createdAt = "created_at"
        case expiredAt = "expired_at"
        case updatedAtRelative = "updated_at_relative"
        case createdAtRelative = "created_at_relative"
        case expiredAtRelative = "expired_at_relative"
    }
}

struct FileMeta: Codable, Sendable {
    let filename: String
    let contentType: String
    let bytes: Int?
    let bytesReadable: String?
    let md5: String?
    let sha256: String?
    let updatedAt: String?
    let createdAt: String?
    let updatedAtRelative: String?
    let createdAtRelative: String?

    enum CodingKeys: String, CodingKey {
        case filename
        case contentType = "content-type"
        case bytes
        case bytesReadable = "bytes_readable"
        case md5
        case sha256
        case updatedAt = "updated_at"
        case createdAt = "created_at"
        case updatedAtRelative = "updated_at_relative"
        case createdAtRelative = "created_at_relative"
    }
}

struct BinInfo: Codable, Sendable {
    let bin: BinDetail
    let files: [FileDetail]?

    var fileList: [FileDetail] {
        files ?? []
    }

    struct BinDetail: Codable, Sendable {
        let id: String
        let readonly: Bool
        let bytes: Int
        let bytesReadable: String
        let files: Int
        let updatedAt: String
        let createdAt: String
        let expiredAt: String

        enum CodingKeys: String, CodingKey {
            case id, readonly, bytes, files
            case bytesReadable = "bytes_readable"
            case updatedAt = "updated_at"
            case createdAt = "created_at"
            case expiredAt = "expired_at"
        }
    }

    struct FileDetail: Codable, Sendable, Identifiable {
        let filename: String
        let contentType: String?
        let bytes: Int
        let bytesReadable: String?

        enum CodingKeys: String, CodingKey {
            case filename
            case contentType = "content-type"
            case bytes
            case bytesReadable = "bytes_readable"
        }
        var id: String { filename }
        var sizeFormatted: String {
            bytesReadable ?? ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
        }
        var extIcon: String {
            let ext = (filename as NSString).pathExtension.lowercased()
            switch ext {
            case "pdf": return "doc.text"
            case "zip", "tar", "gz", "rar", "7z": return "doc.zipper"
            case "png", "jpg", "jpeg", "gif", "webp", "heic": return "photo"
            case "mp4", "mov", "avi", "mkv": return "video"
            case "mp3", "wav", "flac", "aac": return "music.note"
            case "md", "txt", "rtf": return "doc.text"
            default: return "doc"
            }
        }
    }
}
