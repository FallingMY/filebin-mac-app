import CryptoKit
import Foundation

actor FilebinAPI {
    static let baseURL = URL(string: "https://filebin.net")!

    private let session: URLSession
    private let decoder: JSONDecoder

    init(session: URLSession = .shared) {
        self.session = session
        self.decoder = JSONDecoder()
        self.decoder.keyDecodingStrategy = .convertFromSnakeCase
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

    func upload(data: Data, filename: String, to bin: String? = nil) async throws -> (binId: String, response: UploadResponse) {
        let binPath = bin ?? UUID().uuidString.lowercased()
        let encodedFilename = filename.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? filename
        let url = Self.baseURL.appending(path: binPath).appending(path: encodedFilename)
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = data
        request.setValue(sha256Hex(for: data), forHTTPHeaderField: "Content-SHA256")

        let (responseData, response) = try await perform(request)
        try validate(response, data: responseData)

        do {
            let uploadResponse = try decoder.decode(UploadResponse.self, from: responseData)
            return (uploadResponse.bin.id, uploadResponse)
        } catch {
            throw APIError.networkError(error.localizedDescription)
        }
    }

    func download(from bin: String, filename: String) async throws -> (data: Data, mimeType: String) {
        let encodedFilename = filename.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? filename
        let url = Self.baseURL.appending(path: bin).appending(path: encodedFilename)
        var request = URLRequest(url: url)
        request.httpMethod = "GET"

        let (data, response) = try await perform(request)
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
            throw APIError.networkError(error.localizedDescription)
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

    func downloadArchive(bin: String, format: ArchiveFormat = .zip) async throws -> Data {
        let url = Self.baseURL.appending(path: bin).appending(path: "archive").appending(path: format.rawValue)
        var request = URLRequest(url: url)
        request.httpMethod = "GET"

        let (data, response) = try await perform(request)
        try validate(response, data: data)
        return data
    }

    private func perform(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        do {
            let (data, response) = try await session.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse else {
                throw APIError.invalidResponse
            }
            return (data, httpResponse)
        } catch let error as APIError {
            throw error
        } catch {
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

enum ArchiveFormat: String, Sendable {
    case zip
    case tar
}

struct UploadResponse: Codable, Sendable {
    let bin: BinMeta
    let file: FileMeta
}

struct BinMeta: Codable, Sendable {
    let id: String
    let readonly: Bool
    let bytes: Int
    let bytesReadable: String
    let files: Int
    let updatedAt: String
    let createdAt: String
    let expiredAt: String
}

struct FileMeta: Codable, Sendable {
    let filename: String
    let contentType: String
    let bytes: Int
    let bytesReadable: String
    let md5: String?
    let sha256: String?
    let updatedAt: String
    let createdAt: String
}

struct BinInfo: Codable, Sendable {
    let bin: BinDetail

    struct BinDetail: Codable, Sendable {
        let id: String
        let readonly: Bool
        let bytes: Int
        let bytesReadable: String
        let files: Int
        let updatedAt: String
        let createdAt: String
        let expiredAt: String
    }
}
