import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct UploadView: View {
    @Bindable var uploadQueue: UploadQueue
    var historyStore: HistoryStore
    var onSwitchToHistory: (() -> Void)?

    @State private var pasteMonitor: Any?
    @State private var countdown = 0
    @State private var countdownTimer: Timer?

    var body: some View {
        VStack(spacing: 0) {
            switch uploadQueue.uploadState {
            case .complete:
                completeState
            case .failed(let error):
                errorState(error)
            default:
                uploadContent
            }
        }
        .onAppear {
            pasteMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
                if event.modifierFlags.contains(.command) && event.keyCode == 9 {
                    uploadQueue.pasteFromClipboard()
                }
                return event
            }
        }
        .onChange(of: uploadQueue.uploadState) { _, newState in
            if case .complete = newState {
                startCountdown()
            }
        }
        .onDisappear {
            if let monitor = pasteMonitor {
                NSEvent.removeMonitor(monitor)
            }
        }
    }

    // MARK: - Upload Content (idle + uploading)
    private var uploadContent: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 12) {
                    dropZone
                    if !uploadQueue.stagedFiles.isEmpty {
                        stagingArea
                    }
                }
                .padding(12)
            }

            if case .uploading = uploadQueue.uploadState {
                Divider()
                progressBar
                    .padding(12)
            }

            if !uploadQueue.stagedFiles.isEmpty, case .idle = uploadQueue.uploadState {
                Divider()
                uploadActionBar
                    .padding(12)
            }

            if uploadQueue.stagedFiles.isEmpty, case .idle = uploadQueue.uploadState {
                Divider()
                recentSection
                    .padding(12)
            }
        }
    }

    // MARK: - Progress Bar
    private var progressBar: some View {
        VStack(spacing: 8) {
            HStack {
                Image(systemName: "arrow.up.circle.fill")
                    .foregroundColor(.accentColor)
                Text("上传中 (\(uploadQueue.stagedFiles.count) 个文件)...")
                    .font(.callout)
                Spacer()
                Text("\(Int(uploadQueue.uploadProgress * 100))%")
                    .font(.callout.weight(.medium))
                    .foregroundColor(.accentColor)
                    .monospacedDigit()
            }
            ProgressView(value: uploadQueue.uploadProgress, total: 1.0)
                .progressViewStyle(.linear)
                .tint(.accentColor)
                .frame(height: 6)
        }
    }

    // MARK: - Error State
    private func errorState(_ error: String) -> some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "exclamationmark.circle.fill")
                .font(.system(size: 48))
                .foregroundColor(.red)
            Text("上传失败")
                .font(.title2.weight(.semibold))
            Text(error)
                .font(.callout)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)

            HStack(spacing: 12) {
                Button("重试") { retryUpload() }
                    .buttonStyle(.borderedProminent)
                Button("取消") {
                    uploadQueue.uploadState = .idle
                    uploadQueue.uploadProgress = 0
                }
                .buttonStyle(.bordered)
            }
            Spacer()
        }
    }

    // MARK: - Drop Zone
    private var dropZone: some View {
        RoundedRectangle(cornerRadius: 10)
            .strokeBorder(style: StrokeStyle(lineWidth: 2, dash: [6]))
            .foregroundColor(.secondary.opacity(0.35))
            .frame(height: uploadQueue.stagedFiles.isEmpty ? 140 : 80)
            .overlay {
                VStack(spacing: 6) {
                    Image(systemName: "arrow.down.doc")
                        .font(.title)
                        .foregroundColor(.secondary)
                    Text("拖拽文件到此处")
                        .font(.callout)
                        .foregroundColor(.secondary)
                    HStack(spacing: 4) {
                        Button("选择文件") { openFilePicker() }
                            .buttonStyle(.link)
                            .controlSize(.small)
                        Text("或 Cmd+V 粘贴")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }
            .onDrop(of: [.fileURL], isTargeted: nil) { providers in
                handleDrop(providers: providers)
                return true
            }
    }

    // MARK: - Staging
    private var stagingArea: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("待上传 (\(uploadQueue.stagedFiles.count))")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.secondary)
                Spacer()
                Button("清空") { uploadQueue.clearAll() }
                    .buttonStyle(.plain)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            LazyVStack(spacing: 4) {
                ForEach(uploadQueue.stagedFiles) { file in
                    HStack(spacing: 8) {
                        Image(systemName: file.icon)
                            .frame(width: 20)
                        Text(file.filename)
                            .font(.callout)
                            .lineLimit(1)
                        Spacer()
                        Text(file.sizeFormatted)
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Button { uploadQueue.removeFile(id: file.id) } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color(nsColor: .controlBackgroundColor))
                    .cornerRadius(6)
                }
            }
        }
    }

    // MARK: - Upload Action Bar
    private var uploadActionBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "shippingbox")
                .foregroundColor(.secondary)
                .font(.caption)
            TextField("Bin 名称（留空随机）", text: $uploadQueue.binName)
                .textFieldStyle(.plain)
                .font(.callout)

            Button("发送") { startUpload() }
                .buttonStyle(.borderedProminent)
                .disabled(uploadQueue.stagedFiles.isEmpty)
        }
    }

    // MARK: - Recent
    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("最近上传")
                .font(.caption.weight(.semibold))
                .foregroundColor(.secondary)
                .textCase(.uppercase)

            if historyStore.recentRecords.isEmpty {
                Text("暂无上传记录")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .padding(.vertical, 8)
            } else {
                ForEach(historyStore.recentRecords) { item in
                    Button {
                        onSwitchToHistory?()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: item.icon)
                                .frame(width: 20)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(item.title)
                                    .font(.callout)
                                Text("\(item.binId) · \(item.timeAgo)")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            Text("查看 →")
                                .font(.caption)
                                .foregroundColor(.accentColor)
                        }
                        .padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - Complete State
    private var completeState: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 48))
                .foregroundColor(.green)
            Text("上传完成！")
                .font(.title2.weight(.semibold))
            Text("\(uploadQueue.stagedFiles.count) 个文件已发送")
                .foregroundColor(.secondary)

            HStack(spacing: 8) {
                Text(uploadQueue.uploadedURL)
                    .font(.caption)
                    .foregroundColor(.accentColor)
                    .lineLimit(1)
                Button("复制") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(uploadQueue.uploadedURL, forType: .string)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }

            if countdown > 0 {
                Text("\(countdown)s 后自动返回")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .monospacedDigit()
            }

            Button("↩ 返回继续上传") {
                uploadQueue.clearAll()
            }
            .buttonStyle(.plain)
            Spacer()
        }
    }

    // MARK: - Actions
    private func openFilePicker() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.begin { response in
            if response == .OK {
                uploadQueue.addFiles(from: panel.urls)
            }
        }
    }

    private func handleDrop(providers: [NSItemProvider]) {
        for provider in providers {
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                if let data = item as? Data, let url = URL(dataRepresentation: data, relativeTo: nil) {
                    DispatchQueue.main.async {
                        uploadQueue.addFiles(from: [url])
                    }
                }
            }
        }
    }

    private func startUpload() {
        guard !uploadQueue.stagedFiles.isEmpty else { return }
        uploadQueue.uploadState = .uploading
        uploadQueue.uploadProgress = 0

        let chars = "abcdefghijklmnopqrstuvwxyz0123456789"
        let binId = uploadQueue.binName.isEmpty
            ? String((0..<8).map { _ in chars.randomElement()! })
            : uploadQueue.binName
        uploadQueue.uploadedURL = "https://filebin.net/\(binId)"

        let files = Array(uploadQueue.stagedFiles)
        let api = FilebinAPI()

        Task {
            for (i, file) in files.enumerated() {
                print("[Upload] 正在上传: \(i+1)/\(files.count) - \(file.filename)")
                print("[Upload]   path: \(file.url.path)")
                do {
                    let didStartAccessing = file.url.startAccessingSecurityScopedResource()
                    defer { if didStartAccessing { file.url.stopAccessingSecurityScopedResource() } }

                    guard let fileData = try? Data(contentsOf: file.url) else {
                        print("[Upload]   ❌ 无法读取文件数据")
                        uploadQueue.uploadState = .failed("无法读取文件: \(file.filename)\n文件可能已被移动或删除。\n请重新选择文件后再试。")
                        return
                    }
                    print("[Upload]   ✅ 已读取 \(fileData.count) bytes")
                    let fileIdx = i
                    let _ = try await api.upload(data: fileData, filename: file.filename, to: binId, progressHandler: { p in
                        let overall = (Double(fileIdx) + p) / Double(files.count)
                        Task { @MainActor in
                            self.uploadQueue.uploadProgress = overall
                        }
                    })
                } catch let error as FilebinAPI.APIError {
                    uploadQueue.uploadState = .failed("上传失败: \(file.filename)\n\(error.localizedDescription)")
                    return
                } catch {
                    uploadQueue.uploadState = .failed("上传失败: \(file.filename)\n\(error.localizedDescription)")
                    return
                }
            }

            uploadQueue.uploadProgress = 1.0
            let fileInfos = files.map { (name: $0.filename, size: $0.size) }
            historyStore.addRecord(binId: binId, files: fileInfos)
            uploadQueue.uploadState = .complete
        }
    }

    private func retryUpload() {
        uploadQueue.uploadState = .idle
        uploadQueue.uploadProgress = 0
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            startUpload()
        }
    }

    private func startCountdown() {
        countdown = 10
        countdownTimer?.invalidate()
        var remaining = 10
        countdownTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            remaining -= 1
            DispatchQueue.main.async {
                self.countdown = remaining
                if remaining <= 0 {
                    self.countdownTimer?.invalidate()
                    self.uploadQueue.clearAll()
                }
            }
        }
    }
}
