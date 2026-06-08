import AppKit
import SwiftUI

struct DownloadView: View {
    @Bindable var downloadStore: DownloadStore

    @State private var downloadProgress: Double = 0
    @State private var isDownloading = false
    @FocusState private var isInputFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            inputBar
                .padding(12)

            Divider()

            switch downloadStore.currentState {
            case .idle:
                idleState
            case .parsing:
                parsingState
            case .parsed(let info):
                fileList(info)
            case .error(let msg):
                errorState(msg)
            }
        }
        .onAppear {
            isInputFocused = true
        }
    }

    // MARK: - Input Bar
    private var inputBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "link")
                .foregroundColor(.secondary)
            TextField("粘贴 Filebin 链接，如 https://filebin.net/abc123", text: $downloadStore.currentURL)
                .textFieldStyle(.plain)
                .font(.callout)
                .disableAutocorrection(true)
                .focused($isInputFocused)
                .onSubmit { parseBin() }

            Button("粘贴") { pasteFromClipboard() }
                .buttonStyle(.bordered)
                .controlSize(.small)

            Button("解析") { parseBin() }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .disabled(downloadStore.currentURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isDownloading)
        }
    }

    // MARK: - Idle
    private var idleState: some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "arrow.down.to.line.compact")
                .font(.system(size: 40))
                .foregroundColor(.secondary.opacity(0.5))
            Text("粘贴 Filebin 链接开始下载")
                .font(.headline)
                .foregroundColor(.secondary)
            if !downloadStore.currentURL.isEmpty {
                Button("继续解析上次的链接") { parseBin() }
                    .buttonStyle(.link)
                    .controlSize(.small)
            }
            Spacer()
            if !downloadStore.records.isEmpty {
                Divider()
                recentDownloads
                    .padding(.horizontal, 12)
                    .padding(.bottom, 12)
            }
        }
    }

    // MARK: - Parsing
    private var parsingState: some View {
        VStack(spacing: 16) {
            Spacer()
            ProgressView()
                .scaleEffect(1.2)
            Text("正在解析 bin...")
                .font(.callout)
                .foregroundColor(.secondary)
            Spacer()
        }
    }

    // MARK: - File List
    private func fileList(_ info: BinInfo) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Bin: \(info.bin.id)")
                        .font(.callout.weight(.medium))
                    HStack(spacing: 12) {
                        Label("\(info.bin.files) 个文件", systemImage: "doc")
                        Label(info.bin.bytesReadable, systemImage: "arrow.down.circle")
                    }
                    .font(.caption)
                    .foregroundColor(.secondary)
                }
                .padding(.bottom, 4)

                Divider()

                VStack(spacing: 4) {
                    ForEach(info.fileList) { file in
                        HStack(spacing: 8) {
                            Image(systemName: file.extIcon)
                                .frame(width: 20)
                            Text(file.filename)
                                .font(.callout)
                                .lineLimit(1)
                            Spacer()
                            Text(file.sizeFormatted)
                                .font(.caption)
                                .foregroundColor(.secondary)
                            Button("下载") {
                                downloadFile(binId: info.bin.id, file: file)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .disabled(isDownloading)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color(nsColor: .controlBackgroundColor))
                        .cornerRadius(6)
                    }
                }

                if isDownloading {
                    VStack(spacing: 4) {
                        ProgressView(value: downloadProgress, total: 1.0)
                            .progressViewStyle(.linear)
                            .tint(.accentColor)
                        Text("\(Int(downloadProgress * 100))%")
                            .font(.caption.monospacedDigit())
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal, 12)
                }

                HStack(spacing: 8) {
                    Button("下载全部 (ZIP)") {
                        downloadArchive(binId: info.bin.id)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(isDownloading)

                    Button("在浏览器中打开") {
                        if let url = URL(string: "https://filebin.net/\(info.bin.id)") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                    .buttonStyle(.bordered)

                    Spacer()

                    Button("清空") {
                        downloadStore.currentURL = ""
                        downloadStore.currentState = .idle
                    }
                    .buttonStyle(.plain)
                    .foregroundColor(.secondary)
                }
                .controlSize(.small)
            }
            .padding(12)
        }
    }

    // MARK: - Error
    private func errorState(_ msg: String) -> some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 36))
                .foregroundColor(.yellow)
            Text("解析失败")
                .font(.headline)
            Text(msg)
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
            Button("重试") { parseBin() }
                .buttonStyle(.borderedProminent)
            Spacer()
        }
    }

    // MARK: - Recent Downloads
    private var recentDownloads: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("最近下载")
                .font(.caption.weight(.semibold))
                .foregroundColor(.secondary)
                .textCase(.uppercase)

            ForEach(Array(downloadStore.records.prefix(3))) { record in
                HStack(spacing: 8) {
                    Image(systemName: "arrow.down.doc")
                        .frame(width: 20)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(record.binId)
                            .font(.callout)
                        Text("\(record.fileCount) 个文件 · \(record.totalSize) · \(record.timeAgo)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                }
                .padding(.vertical, 4)
            }
        }
    }

    // MARK: - API
    private func parseBin() {
        let text = downloadStore.currentURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        startParsing(text)
    }

    private func pasteFromClipboard() {
        if let text = NSPasteboard.general.string(forType: .string) {
            downloadStore.currentURL = text
            isInputFocused = false
            tryAutoParse(text)
        }
    }

    private func tryAutoParse(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.contains("filebin.net") || trimmed.range(of: "^[a-z0-9]{8,}$", options: .regularExpression) != nil {
            startParsing(trimmed)
        }
    }

    private func startParsing(_ text: String) {
        let binId: String
        let urlText = text.hasPrefix("http") ? text : "https://\(text)"
        if let url = URL(string: urlText) {
            let components = url.pathComponents.filter { $0 != "/" }
            binId = components.first ?? text
        } else {
            binId = text
        }

        downloadStore.currentState = .parsing
        let api = FilebinAPI()

        Task {
            do {
                let info = try await api.queryBin(binId)
                downloadStore.currentState = .parsed(info)
            } catch {
                downloadStore.currentState = .error(error.localizedDescription)
            }
        }
    }

    private func downloadFile(binId: String, file: BinInfo.FileDetail) {
        isDownloading = true
        downloadProgress = 0
        let api = FilebinAPI()

        Task {
            do {
                let (data, _) = try await api.download(from: binId, filename: file.filename) { progress in
                    Task { @MainActor in
                        downloadProgress = progress
                    }
                }
                downloadProgress = 0.5

                let panel = NSSavePanel()
                panel.nameFieldStringValue = file.filename
                panel.canCreateDirectories = true

                let response = await panel.begin()
                if response == .OK, let url = panel.url {
                    try data.write(to: url, options: .atomic)
                    downloadStore.addRecord(
                        binId: binId, fileCount: 1,
                        totalBytes: Int64(file.bytes),
                        destination: url.path
                    )
                }
                isDownloading = false
                downloadProgress = 1.0
            } catch {
                isDownloading = false
                downloadStore.currentState = .error(error.localizedDescription)
            }
        }
    }

    private func downloadArchive(binId: String) {
        isDownloading = true
        downloadProgress = 0
        let api = FilebinAPI()

        Task {
            do {
                let data = try await api.downloadArchive(bin: binId) { progress in
                    Task { @MainActor in
                        downloadProgress = progress
                    }
                }
                downloadProgress = 0.5

                let panel = NSSavePanel()
                panel.nameFieldStringValue = "\(binId).zip"
                panel.canCreateDirectories = true

                let response = await panel.begin()
                if response == .OK, let url = panel.url {
                    try data.write(to: url, options: .atomic)
                    downloadStore.addRecord(
                        binId: binId, fileCount: 0,
                        totalBytes: Int64(data.count),
                        destination: url.path
                    )
                }
                isDownloading = false
                downloadProgress = 1.0
            } catch {
                isDownloading = false
                downloadStore.currentState = .error(error.localizedDescription)
            }
        }
    }
}
