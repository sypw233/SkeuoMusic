import AVFoundation
import Foundation

/// 均衡器：预设表与持久化在 `EqualizerSettings`（纯 Foundation，可单测），
/// 这里只负责把选中的预设写进 AVAudioUnitEQ 节点。
@MainActor
final class EqualizerController {

    static let shared = EqualizerController()

    typealias Preset = EqualizerPreset
    static let presets: [Preset] = EqualizerCatalog.presets

    private let settings: EqualizerSettings

    init(defaults: UserDefaults = .standard) {
        settings = EqualizerSettings(defaults: defaults)
    }

    var selectedName: String { settings.selectedName }

    var selectedPreset: Preset { settings.selectedPreset }

    func select(_ name: String) {
        settings.select(name)
    }

    /// 把当前预设写进均衡器节点。参数来自 `EqualizerCatalog.bandSettings`，
    /// 与单测断言的是同一份换算，所以「预设真的作用到声音」这件事有据可查。
    func apply(to unit: AVAudioUnitEQ) {
        let bandSettings = settings.bandSettings
        for (index, band) in unit.bands.enumerated() {
            guard index < bandSettings.count else { break }
            let setting = bandSettings[index]
            band.filterType = .parametric
            band.frequency = setting.frequency
            band.bandwidth = setting.bandwidth
            band.gain = setting.gain
            band.bypass = setting.bypass
        }
        unit.globalGain = 0
    }
}
