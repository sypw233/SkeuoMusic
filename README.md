# SkeuoMusic

iOS 5 拟物风格的音乐播放器，用 iOS 27 SDK 构建，最低支持 iOS 26.0，由 GitHub Actions 自动出包。

当前阶段：应用基础框架。本地播放已打通，界面是骨架版，拟物质感待设计稿确定后重做。

## 目录结构

```
App/            应用入口：AppDelegate、SceneDelegate、组合根、根容器
Sources/
  Theme/        视觉 token：颜色、尺寸、字体
  Components/   自绘组件：渐变底板、导航栏、标签栏、按钮、滑块、单元格
  Domain/       领域模型：Track、TrackSource、PlaybackQueue、PlayerEngine
  Data/         来源实现：沙盒文件、系统资料库、导入、资料库聚合
  Player/       播放引擎、音频会话、锁屏与远程控制
  Features/     页面：歌曲列表、正在播放、占位页
Tests/          单元测试
Resources/      资源目录
project.yml     XcodeGen 工程描述
```

工程文件由 XcodeGen 生成，不入库。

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

支持常见音频格式：mp3、m4a、aac、wav、aiff、flac、caf 等。

## 设计约束

用 iOS 27 SDK 构建时，系统标准控件一律渲染为新外观，界面兼容模式开关不再生效。因此本项目的导航栏、标签栏、按钮、滑块、弹窗全部自绘，不依赖系统外观。

## 后续扩展

曲目来源通过 `TrackSource` 协议接入，本地文件与系统资料库已经实现。接入流媒体只需新增一个实现，界面与播放队列不需要改动。
