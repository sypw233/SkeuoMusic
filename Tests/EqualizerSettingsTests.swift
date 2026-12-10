import XCTest
@testable import SkeuoMusic

/// 均衡器的纯逻辑验证（不依赖 AVFoundation，macOS 与 Linux 都能跑）：
/// 预设表、频段换算、持久化、以及「关闭」时旁路。
final class EqualizerSettingsTests: XCTestCase {

    private func makeDefaults() -> UserDefaults {
        let suite = "equalizer.settings.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }

    func testEveryPresetHasFiveBands() {
        for preset in EqualizerCatalog.presets {
            XCTAssertEqual(preset.gains.count, EqualizerBands.frequencies.count, preset.name)
        }
    }

    func testPresetNamesAreUnique() {
        let names = EqualizerCatalog.presets.map(\.name)
        XCTAssertEqual(names.count, Set(names).count, "预设名重复：\(names)")
    }

    func testBandSettingsMatchPresetTable() {
        guard let rock = EqualizerCatalog.preset(named: "摇滚") else {
            return XCTFail("预设表里没有「摇滚」")
        }

        let settings = EqualizerCatalog.bandSettings(for: rock)

        XCTAssertEqual(settings.map(\.frequency), EqualizerBands.frequencies)
        XCTAssertEqual(settings.map(\.gain), [5, 2, -1, 3, 5])
        XCTAssertTrue(settings.allSatisfy { !$0.bypass }, "选了预设就不该旁路")
        XCTAssertTrue(settings.allSatisfy { $0.bandwidth == 1.0 })
    }

    func testOffPresetBypassesEveryBand() {
        guard let off = EqualizerCatalog.preset(named: "关闭") else {
            return XCTFail("预设表里没有「关闭」")
        }

        let settings = EqualizerCatalog.bandSettings(for: off)

        XCTAssertTrue(settings.allSatisfy { $0.bypass }, "「关闭」必须整体旁路")
        XCTAssertTrue(settings.allSatisfy { $0.gain == 0 })
    }

    func testSelectPersistsAndIgnoresUnknownNames() async {
        await MainActor.run {
            let defaults = makeDefaults()
            let settings = EqualizerSettings(defaults: defaults)
            XCTAssertEqual(settings.selectedName, "关闭")

            settings.select("爵士")
            XCTAssertEqual(settings.selectedName, "爵士")
            XCTAssertEqual(EqualizerSettings(defaults: defaults).selectedName, "爵士", "选择没有持久化")

            settings.select("不存在的预设")
            XCTAssertEqual(settings.selectedName, "爵士", "未知预设不该改掉当前选择")
        }
    }

    func testStoredNameFromOlderVersionFallsBack() async {
        await MainActor.run {
            let defaults = makeDefaults()
            defaults.set("已删除的预设", forKey: EqualizerSettings.storageKey)

            XCTAssertEqual(EqualizerSettings(defaults: defaults).selectedName, "关闭")
        }
    }
}
