import AppKit
import SwiftUI

struct SettingsView: View {
    @AppStorage("launchAtLogin") private var launchAtLogin = true
    @AppStorage("showNotifications") private var showNotifications = true
    @AppStorage("autoCopyLink") private var autoCopyLink = true
    @AppStorage("shortcutDisplay") private var shortcutDisplay = "⌘⇧U"
    @AppStorage("downloadDir") private var downloadDir = "~/Downloads/Filebin"
    @State private var isRecording = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                // 通用
                VStack(alignment: .leading, spacing: 0) {
                    sectionHeader("通用")
                    Divider()
                    HStack {
                        Text("开机自启")
                        Spacer()
                        Toggle("", isOn: $launchAtLogin)
                            .toggleStyle(.switch)
                            .labelsHidden()
                    }
                    .padding(.vertical, 8)
                    Divider()
                    HStack {
                        Text("上传完成通知")
                        Spacer()
                        Toggle("", isOn: $showNotifications)
                            .toggleStyle(.switch)
                            .labelsHidden()
                    }
                    .padding(.vertical, 8)
                    Divider()
                    HStack {
                        Text("自动复制链接")
                        Spacer()
                        Toggle("", isOn: $autoCopyLink)
                            .toggleStyle(.switch)
                            .labelsHidden()
                    }
                    .padding(.vertical, 8)
                }

                // 快捷键
                VStack(alignment: .leading, spacing: 0) {
                    sectionHeader("快捷键")
                    Divider()
                    HStack {
                        Text("全局快捷键")
                        Spacer()
                        Button(isRecording ? "录制中..." : shortcutDisplay) {
                            isRecording = true
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                    .padding(.vertical, 8)
                }

                // 下载
                VStack(alignment: .leading, spacing: 0) {
                    sectionHeader("下载")
                    Divider()
                    HStack(spacing: 10) {
                        Text("默认下载目录")
                        Spacer()
                        Text(downloadDir)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Button("浏览") { chooseDownloadDirectory() }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                    }
                    .padding(.vertical, 8)
                }

                // 关于
                VStack(spacing: 6) {
                    Divider()
                        .padding(.vertical, 8)
                    Image(systemName: "shippingbox.fill")
                        .font(.system(size: 34))
                        .foregroundStyle(Color.accentColor)
                    Text("Filebin v1.0.0")
                        .font(.headline)
                    Text("macOS 原生文件传输工具")
                        .foregroundStyle(.secondary)
                    Text("基于 Filebin API · macOS 14+")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
            }
            .padding(18)
        }
        .overlay(alignment: .topLeading) {
            // 快捷键录制器 - 使用 overlay + visible frame 确保能成为 first responder
            if isRecording {
                ShortcutRecorderView(isRecording: $isRecording, shortcutDisplay: $shortcutDisplay)
                    .frame(width: 1, height: 1)
                    .allowsHitTesting(false)
            }
        }
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.headline)
            .padding(.vertical, 8)
    }

    private func chooseDownloadDirectory() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "选择"
        panel.begin { response in
            if response == .OK, let url = panel.url {
                downloadDir = url.path.replacingOccurrences(of: NSHomeDirectory(), with: "~")
            }
        }
    }
}

// MARK: - Shortcut Recorder
private struct ShortcutRecorderView: NSViewRepresentable {
    @Binding var isRecording: Bool
    @Binding var shortcutDisplay: String

    func makeNSView(context: Context) -> KeyCaptureView {
        let view = KeyCaptureView()
        view.onShortcut = { shortcut in
            shortcutDisplay = shortcut
            isRecording = false
        }
        // 延迟让视图先布局完成再成为 first responder
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            view.window?.makeFirstResponder(view)
        }
        return view
    }

    func updateNSView(_ nsView: KeyCaptureView, context: Context) {
        nsView.onShortcut = { shortcut in
            shortcutDisplay = shortcut
            isRecording = false
        }
        // 每次更新都重新设置 first responder
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            nsView.window?.makeFirstResponder(nsView)
        }
    }

    final class KeyCaptureView: NSView {
        var onShortcut: ((String) -> Void)?

        override var acceptsFirstResponder: Bool { true }

        override func keyDown(with event: NSEvent) {
            // Escape → 恢复默认
            guard event.keyCode != 53 else {
                onShortcut?("⌘⇧U")
                return
            }

            var parts: [String] = []
            if event.modifierFlags.contains(.command) { parts.append("⌘") }
            if event.modifierFlags.contains(.shift) { parts.append("⇧") }
            if event.modifierFlags.contains(.option) { parts.append("⌥") }
            if event.modifierFlags.contains(.control) { parts.append("⌃") }

            let key = event.charactersIgnoringModifiers?.uppercased() ?? ""
            guard !key.isEmpty else { return }
            parts.append(key)
            onShortcut?(parts.joined())
        }
    }
}
