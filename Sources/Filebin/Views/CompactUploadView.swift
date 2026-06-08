import AppKit
import SwiftUI

let compactPanelMinHeight: CGFloat = 200
let compactPanelMaxHeight: CGFloat = 420
let compactPanelRowHeight: CGFloat = 36

struct CompactUploadView: View {
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismiss) private var dismiss
    @Bindable var uploadQueue: UploadQueue
    var historyStore: HistoryStore

    @State private var pasteMonitor: Any?
    @State private var countdown = 0
    @State private var countdownTimer: Timer?

    var body: some View {
        VStack(spacing: 0) {
            switch uploadQueue.uploadState {
            case .complete:
                completeState
            case .failed(let error):
                compactErrorState(error)
            default:
                compactContent
            }
        }
        .frame(width: 360, height: calculatedHeight)
        .background(Color(nsColor: .windowBackgroundColor))
        .onChange(of: uploadQueue.uploadState) { _, newState in
            if case .complete = newState {
                startCountdown()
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
        .onDisappear {
            if let monitor = pasteMonitor {
                NSEvent.removeMonitor(monitor)
            }
        }
    }

    // MARK: - Dynamic Height
    private var calculatedHeight: CGFloat {
        guard !uploadQueue.stagedFiles.isEmpty else { return compactPanelMinHeight }
        let fileArea: CGFloat = CGFloat(min(uploadQueue.stagedFiles.count, 8)) * compactPanelRowHeight
        let inputBar: CGFloat = 36
        let bottomBar: CGFloat = 70
        let padding: CGFloat = 40
        let total = fileArea + inputBar + bottomBar + padding
        return min(max(total, compactPanelMinHeight), compactPanelMaxHeight)
    }

    // MARK: - Content
    private var compactContent: some View {
        VStack(spacing: 0) {
            fileInputBar
                .padding(.horizontal, 12)
                .padding(.top, 12)

            if !uploadQueue.stagedFiles.isEmpty {
                stagingArea
                    .padding(.top, 8)
            } else if case .idle = uploadQueue.uploadState {
                emptyState
            }

            if case .uploading = uploadQueue.uploadState {
                compactProgressBar
                    .padding(.horizontal, 12)
                    .padding(.top, 8)
            }

            Spacer(minLength: 0)

            bottomBar
        }
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Spacer()
            Image(systemName: "square.and.arrow.up")
                .font(.system(size: 28))
                .foregroundColor(.secondary.opacity(0.4))
            Text("选择文件或 Cmd+V 粘贴")
                .font(.caption)
                .foregroundColor(.secondary)
            Spacer()
        }
    }

    private var compactProgressBar: some View {
        VStack(spacing: 4) {
            HStack {
                Text("上传中...")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Spacer()
                Text("\(Int(uploadQueue.uploadProgress * 100))%")
                    .font(.caption.weight(.medium))
                    .foregroundColor(.accentColor)
                    .monospacedDigit()
            }
            ProgressView(value: uploadQueue.uploadProgress, total: 1.0)
                .progressViewStyle(.linear)
                .tint(.accentColor)
        }
    }

    private func compactErrorState(_ error: String) -> some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "exclamationmark.circle.fill")
                .font(.system(size: 36))
                .foregroundColor(.red)
            Text("上传失败")
                .font(.headline)
            Text(error)
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 16)

            HStack(spacing: 8) {
                Button("重试") { retryUpload() }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                Button("取消") {
                    uploadQueue.uploadState = .idle
                    uploadQueue.uploadProgress = 0
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            Spacer()
        }
    }

    private var fileInputBar: some View {
        HStack(spacing: 8) {
            Button { openFilePicker() } label: {
                Label("选择文件", systemImage: "plus.square")
                    .font(.caption)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)

            Button { uploadQueue.pasteFromClipboard() } label: {
                Label("粘贴", systemImage: "clipboard")
                    .font(.caption)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)

            Spacer()

            if !uploadQueue.stagedFiles.isEmpty {
                Text("\(uploadQueue.stagedFiles.count) 个文件")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }

    private var stagingArea: some View {
        ScrollView {
            VStack(spacing: 2) {
                ForEach(uploadQueue.stagedFiles) { file in
                    HStack(spacing: 6) {
                        Image(systemName: file.icon)
                            .frame(width: 16)
                            .font(.caption)
                        Text(file.filename)
                            .font(.caption)
                            .lineLimit(1)
                        Spacer()
                        Text(file.sizeFormatted)
                            .font(.caption2)
                            .foregroundColor(.secondary)
                        Button { uploadQueue.removeFile(id: file.id) } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(Color(nsColor: .controlBackgroundColor))
                    .cornerRadius(4)
                }
            }
            .padding(.horizontal, 12)
        }
    }

    private var bottomBar: some View {
        VStack(spacing: 6) {
            Divider()

            if !uploadQueue.stagedFiles.isEmpty, case .idle = uploadQueue.uploadState {
                HStack(spacing: 8) {
                    Image(systemName: "shippingbox")
                        .foregroundColor(.secondary)
                        .font(.caption2)
                    TextField("Bin 名称（留空随机）", text: $uploadQueue.binName)
                        .textFieldStyle(.plain)
                        .font(.caption)

                    Button("发送") { startUpload() }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                        .disabled(uploadQueue.stagedFiles.isEmpty)
                }
                .padding(.horizontal, 12)
            }

            HStack {
                Spacer()
                Button {
                    openWindow(id: "main")
                    dismiss()
                } label: {
                    HStack(spacing: 4) {
                        Text("打开完整窗口")
                        Image(systemName: "arrow.up.forward.app")
                            .font(.caption2)
                    }
                    .font(.caption)
                    .foregroundColor(.accentColor)
                }
                .buttonStyle(.plain)
                Spacer()
            }
            .padding(.vertical, 6)
        }
    }

    private var completeState: some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 36))
                .foregroundColor(.green)
            Text("上传完成")
                .font(.headline)
            Text(uploadQueue.uploadedURL)
                .font(.caption)
                .foregroundColor(.accentColor)
                .lineLimit(1)
            Button("复制链接") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(uploadQueue.uploadedURL, forType: .string)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)

            if countdown > 0 {
                Text("\(countdown)s 后自动返回")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .monospacedDigit()
            }

            Button("返回") {
                uploadQueue.clearAll()
            }
            .buttonStyle(.plain)
            .font(.caption)
            Spacer()
        }
    }

    private func openFilePicker() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.begin { response in
            if response == .OK {
                self.uploadQueue.addFiles(from: panel.urls)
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
                do {
                    let didStartAccessing = file.url.startAccessingSecurityScopedResource()
                    defer { if didStartAccessing { file.url.stopAccessingSecurityScopedResource() } }

                    guard let fileData = try? Data(contentsOf: file.url) else {
                        uploadQueue.uploadState = .failed("无法读取文件: \(file.filename)\n文件可能已被移动或删除。")
                        return
                    }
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
