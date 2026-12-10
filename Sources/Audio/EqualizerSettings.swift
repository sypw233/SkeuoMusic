import Foundation

/// 均衡器频段：iOS 5 音乐里的均衡器是预设列表，这里用 5 段来描述每个预设。
enum EqualizerBands {
    static let frequencies: [Float] = [60, 250, 1000, 4000, 12000]
}

/// 一个预设：名字 + 与 `EqualizerBands.frequencies` 一一对应的增益（dB）。
struct EqualizerPreset {
    let name: String
    let gains: [Float]
}

/// 单个频段最终写进音频节点的参数。
struct EqualizerBandSetting: Equatable {
    let frequency: Float
    let gain: Float
    let bandwidth: Float
    let bypass: Bool
}

/// 预设表与「预设 → 频段参数」的换算。纯 Foundation，不依赖 AVFoundation，方便单测。
enum EqualizerCatalog {

    static let presets: [EqualizerPreset] = [
        EqualizerPreset(name: "关闭", gains: [0, 0, 0, 0, 0]),
        EqualizerPreset(name: "原声", gains: [0, 0, 0, 0, 0]),
        EqualizerPreset(name: "低音增强", gains: [7, 4, 0, -1, -2]),
        EqualizerPreset(name: "高音增强", gains: [-2, -1, 0, 4, 7]),
        EqualizerPreset(name: "人声", gains: [-2, 2, 5, 3, -1]),
        EqualizerPreset(name: "流行", gains: [-1, 3, 5, 2, -1]),
        EqualizerPreset(name: "摇滚", gains: [5, 2, -1, 3, 5]),
        EqualizerPreset(name: "爵士", gains: [3, 1, -1, 2, 4]),
        EqualizerPreset(name: "古典", gains: [4, 2, -1, -1, 3]),
        EqualizerPreset(name: "电子", gains: [5, 1, -2, 3, 5]),
        EqualizerPreset(name: "舞曲", gains: [6, 2, 0, 2, 4]),
        EqualizerPreset(name: "嘻哈", gains: [5, 3, 0, 1, 3])
    ]

    static func preset(named name: String) -> EqualizerPreset? {
        presets.first { $0.name == name }
    }

    /// 预设 → 五个频段的参数。「关闭」时整体旁路，声音原样输出。
    static func bandSettings(for preset: EqualizerPreset) -> [EqualizerBandSetting] {
        let isOff = preset.name == "关闭"
        return EqualizerBands.frequencies.enumerated().map { index, frequency in
            EqualizerBandSetting(
                frequency: frequency,
                gain: index < preset.gains.count ? preset.gains[index] : 0,
                bandwidth: 1.0,
                bypass: isOff
            )
        }
    }
}

/// 均衡器选择与持久化：存在 UserDefaults，播放引擎在加载曲目时读它并写进音频节点。
@MainActor
final class EqualizerSettings {

    static let storageKey = "equalizer.preset"

    private let defaults: UserDefaults
    private(set) var selectedName: String

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let saved = defaults.string(forKey: Self.storageKey)
        if let saved, EqualizerCatalog.preset(named: saved) != nil {
            selectedName = saved
        } else {
            selectedName = "关闭"
        }
    }

    var selectedPreset: EqualizerPreset {
        EqualizerCatalog.preset(named: selectedName) ?? EqualizerCatalog.presets[0]
    }

    var bandSettings: [EqualizerBandSetting] {
        EqualizerCatalog.bandSettings(for: selectedPreset)
    }

    /// 只接受预设表里有的名字，防止旧版本存下的名字把界面弄成空白。
    func select(_ name: String) {
        guard EqualizerCatalog.preset(named: name) != nil else { return }
        selectedName = name
        defaults.set(name, forKey: Self.storageKey)
    }
}
