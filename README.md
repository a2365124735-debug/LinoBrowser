<div align="center">
  <img width="150" height="150" src="/assets/icon.png" alt="Lino Browser logo">
  <h1>Lino Browser</h1>
  <p>Fast, native WebKit browser for macOS.</p>
  <p>
    <a href="README.md">English</a>
    ·
    <a href="README.zh-CN.md">简体中文</a>
  </p>
</div>
<br/>
<p align="center">
  <a href="https://www.apple.com/macos/"><img src="https://badgen.net/badge/macOS/15+/blue" alt="macOS 15+"></a>
  <a href="https://developer.apple.com/xcode/"><img src="https://badgen.net/badge/Xcode/15+/blue" alt="Xcode 15+"></a>
  <a href="https://swift.org"><img src="https://badgen.net/badge/Swift/5.9/orange" alt="Swift 5.9"></a>
  <a href="https://brew.sh"><img src="https://badgen.net/badge/Homebrew/used/yellow" alt="Homebrew"></a>
  <a href="LICENSE"><img src="https://badgen.net/badge/License/GPL-3.0/green" alt="GPL-3.0"></a>
</p>

> [!NOTE]
> Lino is still in active development and is not ready for daily use yet.

## Overview

Lino Browser is a macOS browser built with SwiftUI, AppKit, and WebKit. The project aims for a native, low-friction browsing experience without layering on unnecessary product surface area.

- Repository: [the-lino/LinoBrowser](https://github.com/the-lino/LinoBrowser)
- Organization: [the-lino](https://github.com/the-lino)
- Current version: `0.2.14`
- Platform: macOS 15 or later, Apple Silicon

## Highlights

- Native macOS UI
- WebKit-based browsing
- Space isolation and sidebar tabs
- Built-in content blocking and privacy protections
- Search engine customization
- URL suggestions and quick launcher
- Bookmark, history, and browser data import
- Downloads, find in page, passwords, and autofill
- Media playback and Picture in Picture

## Quick Start

```bash
git clone https://github.com/the-lino/LinoBrowser.git
cd LinoBrowser
./scripts/setup.sh
open Lino.xcodeproj
```

The setup script installs required tooling, installs git hooks, and regenerates the Xcode project.

## Development

- Main app target: `lino`
- Project configuration is managed with `XcodeGen` in `project.yml`
- Regenerate the project after config changes with `xcodegen`
- Debug builds can be produced with `./scripts/xcbuild-debug.sh`
- Run tests in Xcode with `Product > Test` or via `xcodebuild test -scheme lino -destination "platform=macOS"`
- Release packaging uses `./scripts/build.sh` and requires local signing credentials from `.env`. See `.env.example`.

## License

Lino Browser is licensed under [GPL-3.0](LICENSE). It is a modified fork of [Ora Browser](https://github.com/the-ora/browser) (GPL-3.0). Third-party libraries used by this project are licensed under their own open-source licenses. See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
