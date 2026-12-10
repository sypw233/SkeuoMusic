# 在没有 Mac 的 Linux 上编译（xtool）

[xtool](https://github.com/xtool-org/xtool) 是 Xcode 的跨平台替代品：用 SwiftPM / Xcode 工程编译 iOS App，
能签名、能装到真机。2.0 起支持**直接构建 .xcodeproj**，正好对上本工程。

## 它需要什么

| 依赖 | 说明 |
|---|---|
| Linux x86_64 / aarch64 | 本工程在 Linux 上只用到 xtool 自带的 Swift 6.2 工具链 |
| Darwin SDK | 唯一硬门槛。必须由 `Xcode.xip` / `Xcode.app` / `darwin.xtoolsdk` 生成 |
| 磁盘 | 解包 Xcode + 生成 SDK，预留 20GB 比较稳 |
| 内存 | 4GB 起；链接 UIKit 目标建议 8GB |

Darwin SDK 只能来自 Apple（developer.apple.com 需登录）。装好一次后，`~/.swiftpm` 里会留下
`darwin.artifactbundle`，同一台机器以后都能离线编译。

## 用法

```bash
# 一次性：安装 xtool 与 SDK
xtool sdk install /path/to/Xcode.xip      # 或在 Mac 上：xtool sdk install /Applications/Xcode.app

# 每次编译
Tools/xtool/build.sh release
```

产物：`SkeuoMusic-unsigned.ipa`，日志：`build/xtool-build.log`。

## 和 GitHub Actions 的关系

Actions 跑不起来时（账号级故障），这条路可以在任意一台 Linux 上独立完成编译，
不依赖 GitHub 的 macOS runner 池。
