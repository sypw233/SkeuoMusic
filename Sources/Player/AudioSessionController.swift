import AVFoundation

enum AudioSessionController {

    /// 激活后台播放所需的音频会话。后续要在这里补打断与路由变化的处理。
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
