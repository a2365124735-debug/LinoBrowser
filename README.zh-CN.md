<div align="center">
  <img width="150" height="150" src="/assets/icon.png" alt="Lino Browser logo">
  <h1>Lino Browser</h1>
  <p>面向 macOS 的原生 WebKit 浏览器。</p>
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
> Lino 仍在积极开发中，目前还不适合作为日常主力浏览器。

## 概述

Lino Browser 是一款使用 SwiftUI、AppKit 和 WebKit 构建的 macOS 浏览器。项目目标是提供原生、低干扰的浏览体验，不额外堆叠不必要的产品功能。

- 仓库：[the-lino/LinoBrowser](https://github.com/the-lino/LinoBrowser)
- 组织：[the-lino](https://github.com/the-lino)
- 当前版本：`0.2.14`
- 平台：macOS 15 及以上，Apple Silicon

## 亮点

- 原生 macOS 界面
- 基于 WebKit 的浏览
- Space 隔离与侧边栏标签页
- 内置内容拦截与隐私保护
- 搜索引擎自定义
- 地址建议与快速启动器
- 书签、历史记录与浏览器数据导入
- 下载、页内查找、密码与自动填充
- 媒体播放与画中画

## 快速开始

```bash
git clone https://github.com/the-lino/LinoBrowser.git
cd LinoBrowser
./scripts/setup.sh
open Lino.xcodeproj
```

安装脚本会安装所需工具、配置 Git hooks，并重新生成 Xcode 工程。

## 开发

- 主应用 target：`lino`
- 工程配置由 `project.yml` 中的 `XcodeGen` 管理
- 修改配置后，使用 `xcodegen` 重新生成工程
- 调试构建可使用 `./scripts/xcbuild-debug.sh`
- 在 Xcode 中通过 `Product > Test` 运行测试，或使用 `xcodebuild test -scheme lino -destination "platform=macOS"`
- 正式打包使用 `./scripts/build.sh`，需要 `.env` 中的本地签名配置。参见 `.env.example`。

## 许可证

Lino Browser 使用 [GPL-3.0](LICENSE) 许可证。本项目是 [Ora Browser](https://github.com/the-ora/browser)（GPL-3.0）的修改版分支。项目使用的第三方库遵循各自的开源许可证。参见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。
