import UIKit

/// 性能探针：只在启动参数带 `--perf-probe` 时启用，把冷启动首帧耗时与采样窗口内的帧数写到界面上，
/// 由 UI 测试读出来打印到 CI 日志。不开参数时对正常运行零影响。
@MainActor
final class PerfProbe {

    static let shared = PerfProbe()

    private(set) var firstFrameMilliseconds: Double = 0
    private(set) var frameCount = 0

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
    func attachReport(to view: UIView) {
        guard isEnabled, reportLabel == nil else { return }
        let label = UILabel()
        label.text = "perf-pending"
        label.font = .monospacedSystemFont(ofSize: 10, weight: .regular)
        label.textColor = UIColor(white: 0.55, alpha: 1)
        label.backgroundColor = UIColor(white: 0, alpha: 0.6)
        label.numberOfLines = 0
        label.accessibilityIdentifier = "perf-report"
        label.isAccessibilityElement = true
        label.accessibilityLabel = "perf-report"
        label.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(label)
        view.isUserInteractionEnabled = true
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 4),
            label.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -40)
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
        reportLabel?.text = String(
            format: "first-frame=%.0fms fps=%.0f window=%.1fs screen-max=%dHz frames=%d",
            firstFrameMilliseconds, fps, elapsed, UIScreen.main.maximumFramesPerSecond, frameCount
        )
    }
}
