import UIKit

/// 图标的无障碍名称：图标按钮没有文字，VoiceOver 与界面走查都靠它。
extension SkeuoIcon.Kind {

    var accessibilityName: String {
        switch self {
        case .back: return "返回"
        case .list: return "曲目列表"
        case .playing: return "正在播放"
        case .speaker: return "正在播放"
        case .search: return "搜索"
        case .previous: return "上一首"
        case .play: return "播放"
        case .pause: return "暂停"
        case .next: return "下一首"
        case .airplay: return "AirPlay"
        case .repeatAll: return "重复"
        case .repeatOne: return "重复一首"
        case .shuffle: return "随机"
        case .genius: return "Genius"
        case .pingLike: return "喜欢"
        case .star, .starFilled: return "评分"
        case .playlist: return "播放列表"
        case .artist: return "艺人"
        case .song: return "歌曲"
        case .album: return "专辑"
        case .more: return "更多"
        case .chevron: return "更多"
        }
    }
}

/// 图标一律使用系统提供的 SF Symbols，不再自己画路径。
/// 统一转成模板图，由外部 `tintColor` 着色，尺寸按 SF Symbol 的 pointSize 配置。
enum SkeuoIcon {

    enum Kind: Equatable {
        case playlist, artist, song, album, more
        case back, list, search, playing, speaker, chevron
        case previous, play, pause, next, airplay
        case repeatAll, repeatOne, shuffle, genius
        case pingLike
        case star, starFilled
    }

    /// 每种图标对应哪个 SF Symbol。挑的都是语义和 2011 年那套图形最接近的。
    static func symbolName(for kind: Kind) -> String {
        switch kind {
        case .playlist: return "music.note.list"
        case .artist: return "music.mic"
        case .song: return "music.note"
        case .album: return "square.stack"
        case .more: return "ellipsis"
        case .back: return "chevron.left"
        case .list: return "list.bullet"
        case .search: return "magnifyingglass"
        case .playing: return "speaker.wave.2.fill"
        case .speaker: return "speaker.wave.2.fill"
        case .chevron: return "chevron.right"
        case .previous: return "backward.fill"
        case .play: return "play.fill"
        case .pause: return "pause.fill"
        case .next: return "forward.fill"
        case .airplay: return "airplayaudio"
        case .repeatAll: return "repeat"
        case .repeatOne: return "repeat.1"
        case .shuffle: return "shuffle"
        case .genius: return "atom"
        case .pingLike: return "hand.thumbsup"
        case .star: return "star"
        case .starFilled: return "star.fill"
        }
    }

    static func image(_ kind: Kind, size: CGFloat) -> UIImage {
        let configuration = UIImage.SymbolConfiguration(pointSize: size, weight: .regular)
        let symbol = UIImage(systemName: symbolName(for: kind), withConfiguration: configuration)
            ?? UIImage(systemName: "questionmark", withConfiguration: configuration)
        return (symbol ?? UIImage()).withRenderingMode(.alwaysTemplate)
    }
}
