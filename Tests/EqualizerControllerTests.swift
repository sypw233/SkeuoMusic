import AVFoundation
import XCTest
@testable import SkeuoMusic

@MainActor
final class EqualizerControllerTests: XCTestCase {

    private func makeDefaults() -> UserDefaults {
        let suite = "equalizer.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }

    /// 选中预设后，均衡器节点上五段的增益与频率必须和预设表一致——这是「均衡器真的作用于声音」的证据。
    func testSelectedPresetIsWrittenIntoEQNode() {
        let controller = EqualizerController(defaults: makeDefaults())
        controller.select("摇滚")

        let unit = AVAudioUnitEQ(numberOfBands: EqualizerBands.frequencies.count)
        controller.apply(to: unit)

        XCTAssertEqual(unit.bands.map(\.gain), [5, 2, -1, 3, 5])
        XCTAssertEqual(unit.bands.map(\.frequency), EqualizerBands.frequencies)
        XCTAssertTrue(unit.bands.allSatisfy { !$0.bypass })
    }

    func testSelectionPersistsAcrossInstances() {
        let defaults = makeDefaults()
        let first = EqualizerController(defaults: defaults)
        first.select("爵士")
        let second = EqualizerController(defaults: defaults)
        XCTAssertEqual(second.selectedName, "爵士")
    }

    func testUnknownPresetIsIgnored() {
        let controller = EqualizerController(defaults: makeDefaults())
        controller.select("不存在的预设")
        XCTAssertEqual(controller.selectedName, "关闭")
    }

    func testEveryPresetHasFiveBands() {
        for preset in EqualizerController.presets {
            XCTAssertEqual(preset.gains.count, EqualizerBands.frequencies.count, preset.name)
        }
    }
}
