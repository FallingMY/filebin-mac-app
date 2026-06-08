# Filebin

[![Swift](https://img.shields.io/badge/Swift-6.0-F05138?logo=swift)](https://swift.org)
[![macOS](https://img.shields.io/badge/macOS-14+-007AFF?logo=apple)](https://developer.apple.com/macos)
[![License](https://img.shields.io/badge/License-MIT-blue)](LICENSE)

> [English](README.en.md) · 中文

原生 macOS 菜单栏应用，基于 [Filebin](https://filebin.net) 的文件传输工具 —— 在菜单栏中上传、下载和管理文件 bin。

## 功能

- **菜单栏快速上传** — 拖拽文件或通过文件选择器上传
- **下载文件/归档** — 粘贴 Filebin 链接，浏览文件，单个下载或打包 ZIP
  - 实时下载进度 + 百分比显示
- **上传/下载历史** — 持久化记录，支持搜索
- **设置项** — 默认保存位置、下载目录、清空数据
- **纯原生** — SwiftUI + AppKit，非 Web 套壳

## 系统要求

- macOS 14 (Sonoma) 或更高
- Apple Silicon / Intel Mac

## 安装

[下载最新 Release](https://github.com/FallingMY/filebin-mac-app/releases/latest)：

1. 解压 `Filebin.zip`
2. 右键 `Filebin.app` → **打开**（首次启动需要，因采用 ad-hoc 签名）
3. 应用运行在菜单栏，无 Dock 图标

> **注意：** 应用使用 ad-hoc 签名，未经公证。首次打开时 macOS 可能提示无法验证开发者。
> 后续版本会使用 Developer ID 签名 + 公证。

## 自行构建

```bash
git clone https://github.com/FallingMY/filebin-mac-app.git
cd filebin-mac-app
swift build -c release
```

编译产物在 `.build/release/Filebin`。

构建可分发 `.app` 包：

```bash
swift build -c release
cp .build/release/Filebin /path/to/Filebin.app/Contents/MacOS/
```

## 使用说明

| 操作 | 方法 |
|------|------|
| 上传 | 点击菜单栏图标 → 拖拽文件或选择文件 |
| 下载 | 粘贴链接 `https://filebin.net/<bin_id>` → 解析 → 选择文件 |
| 历史 | 在 History 标签页查看所有记录 |
| 设置 | 在 Settings 标签页配置保存位置等 |
| 显示窗口 | 右键菜单栏图标 → "显示窗口" |
| 退出 | 右键菜单栏图标 → "退出" |

## 技术栈

- **语言：** Swift 6
- **UI：** SwiftUI + AppKit（`MenuBarExtra`、`NSMenu`）
- **网络：** `URLSession` + 自定义 `URLSessionDataDelegate` 实现上传/下载进度回调
- **持久化：** JSON 按日期分片存储（无 Core Data 依赖）
- **依赖：** [HotKey](https://github.com/soffes/HotKey) 键盘快捷键

## 许可证

MIT License — 详见 [LICENSE](LICENSE)。
