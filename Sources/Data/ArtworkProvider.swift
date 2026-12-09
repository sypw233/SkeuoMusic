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
        if track.location.hasPrefix("demo://") {
            return synthesizedArtwork(for: track)
        }
        switch track.source {
        case .localFile:
            return await loadLocalArtwork(track)
        case .mediaLibrary:
            return loadMediaLibraryArtwork(track)
        case .stream:
            return nil
        }
    }

    /// 演示曲目的封面：优先用随包内置的演示封面图（Resources/DemoArtwork），
    /// 找不到时再按专辑名合成一张稳定的渐变封面。
    private func synthesizedArtwork(for track: Track) -> UIImage {
        let key = track.id.rawValue as NSString
        if let cached = cache.object(forKey: key) { return cached }

        if let bundled = Self.bundledDemoArtwork(for: track) {
            cache.setObject(bundled, forKey: key)
            return bundled
        }

        let size = CGSize(width: 600, height: 600)
        let seed = Self.stableSeed(track.album ?? track.title)
        let top = UIColor(
            hue: CGFloat(seed % 360) / 360,
            saturation: 0.5,
            brightness: 0.6,
            alpha: 1
        )
        let bottom = UIColor(
            hue: CGFloat((seed + 36) % 360) / 360,
            saturation: 0.66,
            brightness: 0.24,
            alpha: 1
        )

        let image = UIGraphicsImageRenderer(size: size).image { context in
            let colors = [top.cgColor, bottom.cgColor] as CFArray
            if let gradient = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: colors,
                locations: [0, 1]
            ) {
                context.cgContext.drawLinearGradient(
                    gradient,
                    start: .zero,
                    end: CGPoint(x: size.width, y: size.height),
                    options: []
                )
            }

            // 斜向的柔光，让纯渐变不至于发平。
            let glowColors = [
                UIColor.white.withAlphaComponent(0.22).cgColor,
                UIColor.white.withAlphaComponent(0).cgColor
            ] as CFArray
            if let glow = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: glowColors,
                locations: [0, 1]
            ) {
                context.cgContext.drawRadialGradient(
                    glow,
                    startCenter: CGPoint(x: size.width * 0.3, y: size.height * 0.24),
                    startRadius: 0,
                    endCenter: CGPoint(x: size.width * 0.3, y: size.height * 0.24),
                    endRadius: size.width * 0.75,
                    options: []
                )
            }

            let initial = String((track.album ?? track.title).prefix(1)).uppercased()
            let attributes: [NSAttributedString.Key: Any] = [
                .font: SkeuoTheme.Font.coverInitial(),
                .foregroundColor: UIColor.white.withAlphaComponent(0.9)
            ]
            let bounds = (initial as NSString).size(withAttributes: attributes)
            (initial as NSString).draw(
                at: CGPoint(
                    x: (size.width - bounds.width) / 2,
                    y: (size.height - bounds.height) / 2
                ),
                withAttributes: attributes
            )
        }

        cache.setObject(image, forKey: key)
        return image
    }

    /// 字符串的稳定散列：Swift 自带的 hashValue 每次启动都会变，不能用来决定颜色。
    private static func stableSeed(_ text: String) -> Int {
        var seed = 7
        for scalar in text.unicodeScalars {
            seed = (seed * 31 + Int(scalar.value)) % 100_000
        }
        return seed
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

extension ArtworkProvider {

    /// 演示封面图按专辑 id 命名：`demo-<专辑id>.png`，由工程脚本预先缩到 600×600。
    private static func bundledDemoArtwork(for track: Track) -> UIImage? {
        guard track.location.hasPrefix("demo://") else { return nil }
        let albumID = track.location
            .replacingOccurrences(of: "demo://", with: "")
            .split(separator: "/")
            .first
            .map(String.init)
        guard let albumID else { return nil }
        return UIImage(named: "demo-\(albumID)")
    }
}
