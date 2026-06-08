# Filebin

[![Swift](https://img.shields.io/badge/Swift-6.0-F05138?logo=swift)](https://swift.org)
[![macOS](https://img.shields.io/badge/macOS-14+-007AFF?logo=apple)](https://developer.apple.com/macos)
[![License](https://img.shields.io/badge/License-MIT-blue)](LICENSE)

A native macOS menu bar app for [Filebin](https://filebin.net) — upload, download, and manage file bins right from your menu bar.

![AppIcon](https://img.shields.io/badge/icon-shippingbox-blue)

## Features

- **Menu bar quick upload** — drag & drop or pick files from menu bar popover
- **Download files** — paste a Filebin URL, browse files, download individually or as ZIP archive
  - Real-time download progress with percentage
- **Upload history** — persistent history of uploaded/downloaded bins with search
- **Settings** — default save location, download destination, clear data
- **Fully native** — SwiftUI + AppKit, no web wrappers

## Requirements

- macOS 14 (Sonoma) or later
- Apple Silicon or Intel Mac

## Installation

[Download the latest release](https://github.com/FallingMY/filebin-mac-app/releases/latest) and:

1. Unzip `Filebin.zip`
2. Right-click `Filebin.app` → **Open** (first launch only, due to ad-hoc signing)
3. App runs in menu bar — no Dock icon

> **Note:** The app is ad-hoc signed but not notarized. macOS may show a warning on first launch.
> A Developer ID–signed + notarized version will follow in a future release.

## Build from Source

```bash
git clone https://github.com/FallingMY/filebin-mac-app.git
cd filebin-mac-app
swift build -c release
```

The binary will be at `.build/release/Filebin`.

To build a distributable `.app` bundle:

```bash
swift build -c release
cp .build/release/Filebin /path/to/Filebin.app/Contents/MacOS/
```

## Usage

| Action | How |
|---|---|
| Upload | Click menu bar icon → drop files or pick via file dialog |
| Download | Paste `https://filebin.net/<bin_id>` → parse → pick files |
| History | View all past uploads/downloads in the History tab |
| Settings | Configure save location and other preferences |
| Show Window | Right-click menu bar icon → "显示窗口" |
| Quit | Right-click menu bar icon → "退出" |

## Tech Stack

- **Language:** Swift 6
- **UI:** SwiftUI + AppKit (`MenuBarExtra`, `NSMenu`)
- **Networking:** `URLSession` with custom `URLSessionDataDelegate` for upload/download progress
- **Persistence:** JSON files organized by date (no Core Data dependency)
- **Dependencies:** [HotKey](https://github.com/soffes/HotKey) for keyboard shortcuts

## License

MIT License — see [LICENSE](LICENSE).
