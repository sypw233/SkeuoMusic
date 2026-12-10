import UIKit

/// 性能探针：只在启动参数带 `--perf-probe` 时启用，把冷启动首帧耗时与采样窗口内的帧数写到界面上，
/// 由 UI 测试读出来打印到 CI 日志。不开参数时对正常运行零影响。
@MainActor
final class PerfProbe {

    static let shared = PerfProbe()

    private(set) var firstFrameMilliseconds: Double = 0
    private(set) var frameCount = 0
    /// 启动各阶段耗时（毫秒，自进程启动算起），用来定位冷启动慢在哪一段。
    private(set) var stages: [(name: String, milliseconds: Double)] = []

    /// 进程真正的启动时刻（含 dyld 与静态初始化），从内核取，不是从某个类初始化开始算。
    private let processStart = PerfProbe.kernelProcessStartUptime() ?? ProcessInfo.processInfo.systemUptime
    private var displayLink: CADisplayLink?
    private var windowStart: CFTimeInterval = 0
    private weak var reportLabel: UILabel?

    /// 用 sysctl 拿进程 p_starttime，换算到与 `systemUptime` 同一时基，这样首帧耗时含启动前的时间。
    private static func kernelProcessStartUptime() -> TimeInterval? {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        guard sysctl(&mib, 4, &info, &size, nil, 0) == 0 else { return nil }
        let start = info.kp_proc.p_starttime
        let startEpoch = Double(start.tv_sec) + Double(start.tv_usec) / 1_000_000
        let bootEpoch = Date().timeIntervalSince1970 - ProcessInfo.processInfo.systemUptime
        return startEpoch - bootEpoch
    }

    var isEnabled: Bool {
        ProcessInfo.processInfo.arguments.contains("--perf-probe")
    }

    /// 记一个启动阶段：调用处只管打点，报告里按顺序输出。
    /// 同名阶段只记第一次（布局回调会反复触发，不能每次都记）。
    func mark(_ name: String) {
        guard isEnabled else { return }
        guard !stages.contains(where: { $0.name == name }) else { return }
        let ms = (ProcessInfo.processInfo.systemUptime - processStart) * 1000
        stages.append((name, ms))
    }

    /// 首帧上屏时调用（只记第一次），随后自动开始 6 秒采样。
    func markFirstFrame() {
        guard firstFrameMilliseconds == 0 else { return }
        firstFrameMilliseconds = (ProcessInfo.processInfo.systemUptime - processStart) * 1000
        guard isEnabled else { return }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 500_000_000)
            self.beginCounting()
            try? await Task.sleep(nanoseconds: 6_000_000_000)
            self.finishCounting()
        }
    }

    /// 挂一个报告标签，UI 测试按 identifier 读取。
    ///
    /// 两个坑必须避开：
    /// 1. 标签如果压在标签栏/迷你播放条下面，会被无障碍引擎当成「被遮挡」而查不到，
    ///    所以直接挂到 window 最上层。
    /// 2. 一旦手动设置 accessibilityLabel，`report.label` 读到的就是那个名字而不是正文，
    ///    性能数字会解析失败；所以只设 identifier，label 保持为文本本身。
    func attachReport(to view: UIView) {
        guard isEnabled, reportLabel == nil else { return }
        let label = UILabel()
        label.text = "perf-pending"
        label.font = .monospacedSystemFont(ofSize: 9, weight: .regular)
        label.textColor = UIColor(white: 0.75, alpha: 1)
        label.backgroundColor = UIColor(white: 0, alpha: 0.72)
        label.numberOfLines = 0
        label.isAccessibilityElement = true
        label.accessibilityIdentifier = "perf-report"
        label.accessibilityTraits = .staticText
        label.translatesAutoresizingMaskIntoConstraints = false

        let host = view.window ?? view
        host.addSubview(label)
        host.bringSubviewToFront(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: host.leadingAnchor, constant: 4),
            label.topAnchor.constraint(equalTo: host.safeAreaLayoutGuide.topAnchor, constant: 2),
            label.widthAnchor.constraint(lessThanOrEqualToConstant: UIScreen.main.bounds.width - 8)
        ])
        reportLabel = label
    }

    private func beginCounting() {
        frameCount = 0
        windowStart = CACurrentMediaTime()
        let link = CADisplayLink(target: self, selector: #selector(tick))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    @objc private func tick() {
        frameCount += 1
    }

    private func finishCounting() {
        displayLink?.invalidate()
        displayLink = nil
        let elapsed = max(0.001, CACurrentMediaTime() - windowStart)
        let fps = Double(frameCount) / elapsed
        let stageText = stages
            .map { String(format: "%@=%.0f", $0.name, $0.milliseconds) }
            .joined(separator: " ")
        reportLabel?.text = String(
            format: "first-frame=%.0fms %@ fps=%.0f window=%.1fs screen-max=%dHz frames=%d",
            firstFrameMilliseconds,
            stageText.isEmpty ? "stages=none" : stageText,
            fps,
            elapsed,
            UIScreen.main.maximumFramesPerSecond,
            frameCount
        )
    }
}
