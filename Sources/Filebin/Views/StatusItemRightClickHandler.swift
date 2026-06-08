import AppKit
import SwiftUI

/// 为 MenuBarExtra 附加右键菜单
/// 通过全局事件监听检测右键点击，在鼠标位置弹出菜单
struct StatusItemRightClickHandler: NSViewRepresentable {
    let onShowWindow: () -> Void
    let onQuit: () -> Void

    func makeNSView(context: Context) -> NSView {
        let view = RightClickView()
        view.onShowWindow = onShowWindow
        view.onQuit = onQuit
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        (nsView as? RightClickView)?.onShowWindow = onShowWindow
        (nsView as? RightClickView)?.onQuit = onQuit
    }

    final class RightClickView: NSView {
        var onShowWindow: (() -> Void)?
        var onQuit: (() -> Void)?
        private var monitor: Any?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard window != nil else {
                if let m = monitor { NSEvent.removeMonitor(m); monitor = nil }
                return
            }
            // 全局右键监听
            monitor = NSEvent.addGlobalMonitorForEvents(matching: .rightMouseDown) { [weak self] event in
                self?.handleRightClick(event)
            }
        }

        private func handleRightClick(_ event: NSEvent) {
            let screenHeight = NSScreen.main?.frame.height ?? 0
            let menuBarHeight: CGFloat = 24
            // 菜单栏在屏幕顶部，点击在菜单栏区域则触发
            if event.locationInWindow.y >= screenHeight - menuBarHeight {
                DispatchQueue.main.async {
                    self.showMenu()
                }
            }
        }

        private func showMenu() {
            let menu = NSMenu()
            menu.addItem(withTitle: "显示窗口", action: #selector(showWindowAction), keyEquivalent: "")
            menu.addItem(NSMenuItem.separator())
            menu.addItem(withTitle: "退出", action: #selector(quitAction), keyEquivalent: "q")

            // 在鼠标位置弹出
            let mouseLocation = NSEvent.mouseLocation
            menu.popUp(positioning: nil, at: mouseLocation, in: nil)
        }

        @objc private func showWindowAction() { onShowWindow?() }
        @objc private func quitAction() { onQuit?() }
    }
}
