# SkeuoMusic

iOS 5 拟物风格的音乐播放器，用 iOS 27 SDK 构建，最低支持 iOS 26.0，由 GitHub Actions 自动出包。

当前阶段：界面已按定稿设计稿实现（歌曲列表、正在播放、更多控制、曲目列表），本地播放与系统资料库播放已打通。播放列表、艺人、专辑、更多四个标签页仍是占位页。

## 目录结构

```
App/            应用入口：AppDelegate、SceneDelegate、组合根、根容器
Sources/
  Theme/        视觉 token：颜色、尺寸、字体
  Components/   自绘组件：渐变底板、导航栏、标签栏、按钮、滑块、单元格、搜索框、自绘图标
  Domain/       领域模型：Track、TrackSource、PlaybackQueue、PlayerEngine
  Data/         来源实现：沙盒文件、系统资料库、导入、资料库聚合、封面缓存、星级评分
  Player/       播放引擎、音频会话、锁屏与远程控制
  Features/     页面：歌曲列表、正在播放、曲目列表、占位页
Tests/          单元测试
Resources/      资源目录
project.yml     XcodeGen 工程描述
```

工程文件由 XcodeGen 生成，不入库。

## 界面实现方式

用 iOS 27 SDK 构建时，系统标准控件一律渲染为新外观，界面兼容模式开关不再生效。因此导航栏、标签栏、按钮、滑块、搜索框、列表单元格全部自绘，图标用 `UIBezierPath` / `CGContext` 画成模板图，不依赖系统外观。

视觉取值集中在 `Sources/Theme/SkeuoTheme.swift`，页面里不写散值。尺寸按现代全面屏放大并保留安全区：导航栏 44 点、标签栏 54 点（另加底部安全区）、列表行 56 点。

## 本地开发

需要 macOS、Xcode 27 与 XcodeGen。

```bash
brew install xcodegen
xcodegen generate
open SkeuoMusic.xcodeproj
```

## 自动构建

推送到 `main`、发起合并请求或手动触发时，`.github/workflows/ios.yml` 会在 `xcode-27` 镜像上生成工程、跑单元测试，并归档出一个无签名的 ipa 作为构建产物。

无签名包需要自行签名后安装到设备。

## 导入音乐

- 应用内点右上角“导入”，从文件 App 选择音频文件。
- 或用电脑通过访达的文件共享，把音频文件放进应用的 Music 目录。

支持常见音频格式：mp3、m4a、aac、wav、aiff、flac、caf 等。首次启动时会请求访问系统音乐资料库，授权后同步进设备的歌曲也会出现在“歌曲”列表里。

## 性能相关的做法

- 本地文件的标签与时长用任务组并行读取，最多同时 8 个文件。
- 封面用 `NSCache` 缓存（上限 60 张），原图先缩到 1200 像素再缓存，占位图只画一次。
- 播放进度每 0.5 秒推送一次，拖动搓擦条时暂停推送，避免无谓的重绘。

## 后续扩展

曲目来源通过 `TrackSource` 协议接入，本地文件与系统资料库已经实现。接入流媒体只需新增一个实现（`TrackSourceKind.stream` 已预留），界面与播放队列不需要改动。
