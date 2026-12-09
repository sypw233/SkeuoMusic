import CarPlay
import Foundation

/// CarPlay 列表模板的构建逻辑。单独抽出来是为了能在单元测试里直接验证：
/// 车机上看到的那份列表，和应用里的曲库是同一份数据。
enum CarPlayContent {

    /// `CPListSection` 每段最多 12 项，超出的会被框架静默丢弃，这里主动按上限截断。
    static let maxItems = 12

    @MainActor
    static func listTemplate(tracks: [Track], onSelect: @escaping (Int) -> Void) -> CPListTemplate {
        let items: [CPListItem] = tracks.prefix(maxItems).enumerated().map { index, track in
            let item = CPListItem(text: track.title, detailText: track.artist)
            item.handler = { _, completion in
                onSelect(index)
                completion()
            }
            return item
        }
        return CPListTemplate(title: "音乐", sections: [CPListSection(items: items)])
    }
}
