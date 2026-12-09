import AVFoundation
import Foundation

/// 均衡器的频段：iOS 5 音乐里的均衡器是预设列表，这里用 5 段来描述每个预设。
enum EqualizerBands {
    static let frequencies: [Float] = [60, 250, 1000, 4000, 12000]
}

/// 均衡器预设与持久化。选择结果存在 UserDefaults，播放引擎在加载曲目时应用到 AVAudioUnitEQ。
@MainActor
final class EqualizerController {

    static let shared = EqualizerController()

    struct Preset {
        let name: String
        /// 与 `EqualizerBands.frequencies` 一一对应的增益（dB）。
        let gains: [Float]
    }

    static let presets: [Preset] = [
        Preset(name: "关闭", gains: [0, 0, 0, 0, 0]),
        Preset(name: "原声", gains: [0, 0, 0, 0, 0]),
        Preset(name: "低音增强", gains: [7, 4, 0, -1, -2]),
        Preset(name: "高音增强", gains: [-2, -1, 0, 4, 7]),
        Preset(name: "人声", gains: [-2, 2, 5, 3, -1]),
        Preset(name: "流行", gains: [-1, 3, 5, 2, -1]),
        Preset(name: "摇滚", gains: [5, 2, -1, 3, 5]),
        Preset(name: "爵士", gains: [3, 1, -1, 2, 4]),
        Preset(name: "古典", gains: [4, 2, -1, -1, 3]),
        Preset(name: "电子", gains: [5, 1, -2, 3, 5]),
        Preset(name: "舞曲", gains: [6, 2, 0, 2, 4]),
        Preset(name: "嘻哈", gains: [5, 3, 0, 1, 3])
    ]

    private static let storageKey = "equalizer.preset"

    private let defaults: UserDefaults

    private(set) var selectedName: String

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let saved = defaults.string(forKey: Self.storageKey)
        if let saved, Self.presets.contains(where: { $0.name == saved }) {
            selectedName = saved
        } else {
            selectedName = "关闭"
        }
    }

    var selectedPreset: Preset {
        Self.presets.first { $0.name == selectedName } ?? Self.presets[0]
    }

    func select(_ name: String) {
        guard Self.presets.contains(where: { $0.name == name }) else { return }
        selectedName = name
        defaults.set(name, forKey: Self.storageKey)
    }

    /// 把当前预设写进均衡器节点。
    func apply(to unit: AVAudioUnitEQ) {
        let preset = selectedPreset
        for (index, band) in unit.bands.enumerated() {
            guard index < EqualizerBands.frequencies.count else { break }
            band.filterType = .parametric
            band.frequency = EqualizerBands.frequencies[index]
            band.bandwidth = 1.0
            band.gain = index < preset.gains.count ? preset.gains[index] : 0
            band.bypass = false
        }
        unit.globalGain = 0
    }
}
