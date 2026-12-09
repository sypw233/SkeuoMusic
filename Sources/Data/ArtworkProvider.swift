import AVFoundation
import MediaPlayer
import UIKit

/// 封面提供方：按曲目来源读取封面并做内存缓存，供正在播放页与曲目列表使用。
/// 缓存用 NSCache（有数量上限，内存紧张时系统会自动清理），大图会先缩到屏幕需要的尺寸再缓存。
@MainActor
final class ArtworkProvider {

    static let shared = ArtworkProvider()

    private let cache = NSCache<NSString, UIImage>()
    private var placeholderImage: UIImage?

    private init() {
        cache.countLimit = 60
    }

    func artwork(for track: Track) async -> UIImage? {
        let key = track.id.rawValue as NSString
        if let cached = cache.object(forKey: key) { return cached }

        let image = await load(track)
        if let image { cache.setObject(image, forKey: key) }
        return image
    }

    /// 没有封面时的占位图：深色渐变加一个音符。只画一次，之后复用。
    func placeholder(size: CGSize) -> UIImage {
        if let placeholderImage { return placeholderImage }

        let renderer = UIGraphicsImageRenderer(size: size)
        let image = renderer.image { context in
            let colors = [
                SkeuoTheme.Color.placeholderArtworkTop.cgColor,
                SkeuoTheme.Color.placeholderArtworkBottom.cgColor
            ] as CFArray
            if let gradient = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: colors,
                locations: [0, 1]
            ) {
                context.cgContext.drawLinearGradient(
                    gradient,
                    start: .zero,
                    end: CGPoint(x: 0, y: size.height),
                    options: []
                )
            }

            let iconSize = min(size.width, size.height) * 0.26
            let icon = SkeuoIcon.image(.song, size: iconSize).withTintColor(
                SkeuoTheme.Color.textOnDarkSecondary,
                renderingMode: .alwaysOriginal
            )
            icon.draw(
                in: CGRect(
                    x: (size.width - iconSize) / 2,
                    y: (size.height - iconSize) / 2,
                    width: iconSize,
                    height: iconSize
                )
            )
        }
        placeholderImage = image
        return image
    }

    private func load(_ track: Track) async -> UIImage? {
        switch track.source {
        case .localFile:
            return await loadLocalArtwork(track)
        case .mediaLibrary:
            return loadMediaLibraryArtwork(track)
        case .stream:
            return nil
        }
    }

    private func loadLocalArtwork(_ track: Track) async -> UIImage? {
        let url = LocalFileSource.defaultDirectory.appendingPathComponent(track.location)
        let asset = AVURLAsset(url: url)
        guard let metadata = try? await asset.load(.commonMetadata) else { return nil }
        for item in metadata where item.commonKey == .commonKeyArtwork {
            if let data = try? await item.load(.dataValue), let image = UIImage(data: data) {
                return downscaled(image)
            }
        }
        return nil
    }

    private func loadMediaLibraryArtwork(_ track: Track) -> UIImage? {
        let raw = track.id.rawValue.replacingOccurrences(of: "library-", with: "")
        guard let persistentID = UInt64(raw) else { return nil }

        let query = MPMediaQuery()
        query.addFilterPredicate(
            MPMediaPropertyPredicate(
                value: NSNumber(value: persistentID),
                forProperty: MPMediaItemPropertyPersistentID
            )
        )
        guard let item = query.items?.first, let artwork = item.artwork else { return nil }
        return artwork.image(at: CGSize(width: 600, height: 600))
    }

    /// 封面原图常常是几兆的大图，这里缩到全面屏 3 倍屏也够用的尺寸，避免占内存和缩放开销。
    private func downscaled(_ image: UIImage, maxSide: CGFloat = 1200) -> UIImage {
        let side = max(image.size.width, image.size.height)
        guard side > maxSide else { return image }

        let ratio = maxSide / side
        let size = CGSize(width: image.size.width * ratio, height: image.size.height * ratio)
        return UIGraphicsImageRenderer(size: size).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }
}
