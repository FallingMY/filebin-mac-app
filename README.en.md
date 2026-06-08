# Filebin

[![Swift](https://img.shields.io/badge/Swift-6.0-F05138?logo=swift)](https://swift.org)
[![macOS](https://img.shields.io/badge/macOS-14+-007AFF?logo=apple)](https://developer.apple.com/macos)
[![License](https://img.shields.io/badge/License-GPL_3.0-blue)](LICENSE)

> English · [中文](README.md)

A macOS menu bar client for [Filebin](https://filebin.net) — upload and download files without opening a browser.

## Features

- **Quick upload from menu bar** — drag & drop or pick files, upload from the popover
- **Download files** — paste a Filebin URL, browse files, download individually or as ZIP
  - Progress bar with percentage
- **History** — records of uploads and downloads, color-coded by expiry, searchable
- **Settings** — configure default save location etc.

## Requirements

- macOS 14 (Sonoma) or later
- Apple Silicon or Intel

## Installation

[Download the latest release](https://github.com/FallingMY/filebin-mac-app/releases/latest):

1. Unzip `Filebin.zip`
2. Right-click `Filebin.app` → **Open** (first launch only — ad-hoc signed, not notarized)
3. App lives in the menu bar, no Dock icon

> Ad-hoc signed only, no notarization. macOS may show a warning on first launch, just right-click to open.

## Build

```bash
git clone https://github.com/FallingMY/filebin-mac-app.git
cd filebin-mac-app
swift build -c release
```

Binary at `.build/release/Filebin`.

## Usage

| Action | How |
|---|---|
| Upload | Click menu bar icon → drop or pick files |
| Download | Paste `https://filebin.net/<bin_id>` → parse → pick files |
| History | View past records in the History tab |
| Settings | Configure preferences in the Settings tab |
| Show Window | Right-click menu bar icon → "显示窗口" |
| Quit | Right-click menu bar icon → "退出" |

## Tech Stack

- **Language:** Swift 6
- **UI:** SwiftUI + AppKit
- **Networking:** URLSession with custom delegate for progress tracking
- **Persistence:** JSON files organized by date
- **Dependencies:** [HotKey](https://github.com/soffes/HotKey)

## License

GPL-3.0 — see [LICENSE](LICENSE).
