import AVFoundation

enum AudioSessionController {

    private static var isActive = false

    /// 激活后台播放所需的音频会话。后续要在这里补打断与路由变化的处理。
    ///
    /// 启动时不激活：激活音频会话要几十毫秒，而首帧之前的时间都要留给界面。
    /// 第一次真正播放时再激活，行为不变。
    static func activateIfNeeded() {
        guard !isActive else { return }
        isActive = true
        activate()
    }

    static func activate() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .default, options: [])
            try session.setActive(true)
        } catch {
            print("[AudioSession] 激活失败：\(error.localizedDescription)")
        }
    }
}
