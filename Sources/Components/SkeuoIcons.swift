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
        case .pingComment: return "评论"
        case .pingLike:
            // Ping 的「喜欢」：竖起的拇指 + 手掌 + 袖口。
            UIBezierPath(roundedRect: CGRect(x: 0.44, y: 0.08, width: 0.22, height: 0.46), cornerRadius: 0.11).fill()
            UIBezierPath(roundedRect: CGRect(x: 0.16, y: 0.44, width: 0.72, height: 0.44), cornerRadius: 0.09).fill()
            UIBezierPath(roundedRect: CGRect(x: 0.06, y: 0.5, width: 0.08, height: 0.32), cornerRadius: 0.03).fill()

        case .pingComment:
            // Ping 的「评论」：椭圆气泡 + 尾巴。
            fillEllipse(cg, center: CGPoint(x: 0.5, y: 0.42), rx: 0.4, ry: 0.28)
            fillTriangle(cg, CGPoint(x: 0.34, y: 0.62), CGPoint(x: 0.28, y: 0.9), CGPoint(x: 0.54, y: 0.68))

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

/// 自绘单色图标。全部按 iOS 5 的线条粗细与视觉重量绘制，输出为模板图，由外部着色。
enum SkeuoIcon {

    enum Kind: Equatable {
        case playlist, artist, song, album, more
        case back, list, search, playing, speaker, chevron
        case previous, play, pause, next, airplay
        case repeatAll, repeatOne, shuffle, genius
        case pingLike, pingComment
        case star, starFilled
    }

    static func image(_ kind: Kind, size: CGFloat) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size))
        let image = renderer.image { context in
            let cg = context.cgContext
            cg.scaleBy(x: size, y: size)
            draw(kind, in: cg)
        }
        return image.withRenderingMode(.alwaysTemplate)
    }

    // MARK: - 绘制

    private static func draw(_ kind: Kind, in cg: CGContext) {
        UIColor.black.setFill()
        UIColor.black.setStroke()
        let line: CGFloat = 0.09

        switch kind {
        case .playlist:
            for y in [0.26, 0.5, 0.74] {
                stroke(cg, from: CGPoint(x: 0.16, y: y), to: CGPoint(x: 0.84, y: y), width: line)
            }

        case .artist:
            fillEllipse(cg, center: CGPoint(x: 0.5, y: 0.32), rx: 0.17, ry: 0.17)
            cg.move(to: CGPoint(x: 0.14, y: 0.88))
            cg.addQuadCurve(to: CGPoint(x: 0.86, y: 0.88), control: CGPoint(x: 0.5, y: 0.36))
            cg.closePath()
            cg.fillPath()

        case .song:
            cg.move(to: CGPoint(x: 0.34, y: 0.2))
            cg.addLine(to: CGPoint(x: 0.78, y: 0.12))
            cg.addLine(to: CGPoint(x: 0.78, y: 0.28))
            cg.addLine(to: CGPoint(x: 0.34, y: 0.36))
            cg.closePath()
            cg.fillPath()
            stroke(cg, from: CGPoint(x: 0.38, y: 0.24), to: CGPoint(x: 0.38, y: 0.7), width: 0.08)
            stroke(cg, from: CGPoint(x: 0.74, y: 0.18), to: CGPoint(x: 0.74, y: 0.64), width: 0.08)
            fillEllipse(cg, center: CGPoint(x: 0.27, y: 0.72), rx: 0.14, ry: 0.11)
            fillEllipse(cg, center: CGPoint(x: 0.63, y: 0.66), rx: 0.14, ry: 0.11)

        case .album:
            strokeRoundRect(
                cg,
                rect: CGRect(x: 0.12, y: 0.12, width: 0.76, height: 0.76),
                radius: 0.14,
                width: line
            )
            strokeEllipse(cg, center: CGPoint(x: 0.5, y: 0.5), rx: 0.22, ry: 0.22, width: line)
            fillEllipse(cg, center: CGPoint(x: 0.5, y: 0.5), rx: 0.06, ry: 0.06)

        case .more:
            for x in [0.2, 0.5, 0.8] {
                fillEllipse(cg, center: CGPoint(x: x, y: 0.5), rx: 0.09, ry: 0.09)
            }

        case .back:
            cg.setLineWidth(0.13)
            cg.setLineCap(.round)
            cg.setLineJoin(.round)
            cg.move(to: CGPoint(x: 0.84, y: 0.5))
            cg.addLine(to: CGPoint(x: 0.2, y: 0.5))
            cg.strokePath()
            cg.move(to: CGPoint(x: 0.46, y: 0.24))
            cg.addLine(to: CGPoint(x: 0.2, y: 0.5))
            cg.addLine(to: CGPoint(x: 0.46, y: 0.76))
            cg.strokePath()

        case .list:
            for y in [0.26, 0.5, 0.74] {
                fillEllipse(cg, center: CGPoint(x: 0.2, y: y), rx: 0.06, ry: 0.06)
                stroke(cg, from: CGPoint(x: 0.4, y: y), to: CGPoint(x: 0.84, y: y), width: line)
            }

        case .search:
            strokeEllipse(cg, center: CGPoint(x: 0.42, y: 0.42), rx: 0.27, ry: 0.27, width: 0.1)
            stroke(cg, from: CGPoint(x: 0.62, y: 0.62), to: CGPoint(x: 0.86, y: 0.86), width: 0.11)

        case .playing:
            fillTriangle(cg, CGPoint(x: 0.26, y: 0.2), CGPoint(x: 0.26, y: 0.8), CGPoint(x: 0.8, y: 0.5))

        case .speaker:
            cg.move(to: CGPoint(x: 0.08, y: 0.4))
            cg.addLine(to: CGPoint(x: 0.24, y: 0.4))
            cg.addLine(to: CGPoint(x: 0.44, y: 0.22))
            cg.addLine(to: CGPoint(x: 0.44, y: 0.78))
            cg.addLine(to: CGPoint(x: 0.24, y: 0.6))
            cg.addLine(to: CGPoint(x: 0.08, y: 0.6))
            cg.closePath()
            cg.fillPath()
            cg.setLineWidth(0.08)
            cg.setLineCap(.round)
            cg.addArc(center: CGPoint(x: 0.48, y: 0.5), radius: 0.2, startAngle: -0.7, endAngle: 0.7, clockwise: false)
            cg.strokePath()
            cg.addArc(center: CGPoint(x: 0.48, y: 0.5), radius: 0.36, startAngle: -0.7, endAngle: 0.7, clockwise: false)
            cg.strokePath()

        case .previous:
            cg.fill(CGRect(x: 0.1, y: 0.2, width: 0.11, height: 0.6))
            fillTriangle(cg, CGPoint(x: 0.88, y: 0.2), CGPoint(x: 0.88, y: 0.8), CGPoint(x: 0.52, y: 0.5))
            fillTriangle(cg, CGPoint(x: 0.52, y: 0.2), CGPoint(x: 0.52, y: 0.8), CGPoint(x: 0.21, y: 0.5))

        case .next:
            cg.fill(CGRect(x: 0.79, y: 0.2, width: 0.11, height: 0.6))
            fillTriangle(cg, CGPoint(x: 0.12, y: 0.2), CGPoint(x: 0.12, y: 0.8), CGPoint(x: 0.48, y: 0.5))
            fillTriangle(cg, CGPoint(x: 0.48, y: 0.2), CGPoint(x: 0.48, y: 0.8), CGPoint(x: 0.79, y: 0.5))

        case .play:
            fillTriangle(cg, CGPoint(x: 0.26, y: 0.14), CGPoint(x: 0.26, y: 0.86), CGPoint(x: 0.84, y: 0.5))

        case .pause:
            cg.fill(CGRect(x: 0.24, y: 0.16, width: 0.19, height: 0.68))
            cg.fill(CGRect(x: 0.57, y: 0.16, width: 0.19, height: 0.68))

        case .airplay:
            cg.setLineWidth(0.09)
            cg.setLineCap(.round)
            cg.setLineJoin(.round)
            cg.move(to: CGPoint(x: 0.12, y: 0.6))
            cg.addLine(to: CGPoint(x: 0.12, y: 0.18))
            cg.addLine(to: CGPoint(x: 0.88, y: 0.18))
            cg.addLine(to: CGPoint(x: 0.88, y: 0.6))
            cg.strokePath()
            fillTriangle(cg, CGPoint(x: 0.5, y: 0.5), CGPoint(x: 0.28, y: 0.86), CGPoint(x: 0.72, y: 0.86))

        case .repeatAll, .repeatOne:
            cg.setLineWidth(0.09)
            cg.setLineCap(.round)
            cg.addArc(center: CGPoint(x: 0.5, y: 0.5), radius: 0.3, startAngle: .pi, endAngle: .pi * 2, clockwise: true)
            cg.strokePath()
            cg.addArc(center: CGPoint(x: 0.5, y: 0.5), radius: 0.3, startAngle: 0, endAngle: .pi, clockwise: true)
            cg.strokePath()
            fillTriangle(cg, CGPoint(x: 0.72, y: 0.36), CGPoint(x: 0.96, y: 0.5), CGPoint(x: 0.72, y: 0.64))
            fillTriangle(cg, CGPoint(x: 0.28, y: 0.36), CGPoint(x: 0.04, y: 0.5), CGPoint(x: 0.28, y: 0.64))
            if kind == .repeatOne {
                stroke(cg, from: CGPoint(x: 0.5, y: 0.34), to: CGPoint(x: 0.5, y: 0.66), width: 0.09)
                stroke(cg, from: CGPoint(x: 0.4, y: 0.42), to: CGPoint(x: 0.5, y: 0.34), width: 0.07)
            }

        case .shuffle:
            stroke(cg, from: CGPoint(x: 0.12, y: 0.3), to: CGPoint(x: 0.8, y: 0.68), width: line)
            stroke(cg, from: CGPoint(x: 0.12, y: 0.7), to: CGPoint(x: 0.8, y: 0.32), width: line)
            fillTriangle(cg, CGPoint(x: 0.72, y: 0.58), CGPoint(x: 0.96, y: 0.72), CGPoint(x: 0.72, y: 0.84))
            fillTriangle(cg, CGPoint(x: 0.72, y: 0.16), CGPoint(x: 0.96, y: 0.28), CGPoint(x: 0.72, y: 0.42))

        case .genius:
            cg.setLineWidth(0.06)
            for degrees in [0.0, 60.0, 120.0] {
                cg.saveGState()
                cg.translateBy(x: 0.5, y: 0.5)
                cg.rotate(by: CGFloat(degrees) * .pi / 180)
                cg.strokeEllipse(in: CGRect(x: -0.42, y: -0.17, width: 0.84, height: 0.34))
                cg.restoreGState()
            }
            fillEllipse(cg, center: CGPoint(x: 0.5, y: 0.5), rx: 0.07, ry: 0.07)

        case .chevron:
            cg.setLineWidth(0.12)
            cg.setLineCap(.round)
            cg.setLineJoin(.round)
            cg.move(to: CGPoint(x: 0.32, y: 0.18))
            cg.addLine(to: CGPoint(x: 0.68, y: 0.5))
            cg.addLine(to: CGPoint(x: 0.32, y: 0.82))
            cg.strokePath()

        case .star, .starFilled:
            // 设计稿里五颗星都是实心星：未评分用暗一些的白色，评分后用纯白。
            let path = starPath(center: CGPoint(x: 0.5, y: 0.52), outer: 0.46, inner: 0.19)
            cg.addPath(path)
            cg.fillPath()
        }
    }

    // MARK: - 基础图元

    private static func stroke(_ cg: CGContext, from: CGPoint, to: CGPoint, width: CGFloat) {
        cg.setLineWidth(width)
        cg.setLineCap(.round)
        cg.move(to: from)
        cg.addLine(to: to)
        cg.strokePath()
    }

    private static func fillTriangle(_ cg: CGContext, _ a: CGPoint, _ b: CGPoint, _ c: CGPoint) {
        cg.move(to: a)
        cg.addLine(to: b)
        cg.addLine(to: c)
        cg.closePath()
        cg.fillPath()
    }

    private static func fillEllipse(_ cg: CGContext, center: CGPoint, rx: CGFloat, ry: CGFloat) {
        cg.fillEllipse(in: CGRect(x: center.x - rx, y: center.y - ry, width: rx * 2, height: ry * 2))
    }

    private static func strokeEllipse(_ cg: CGContext, center: CGPoint, rx: CGFloat, ry: CGFloat, width: CGFloat) {
        cg.setLineWidth(width)
        cg.strokeEllipse(in: CGRect(x: center.x - rx, y: center.y - ry, width: rx * 2, height: ry * 2))
    }

    private static func strokeRoundRect(_ cg: CGContext, rect: CGRect, radius: CGFloat, width: CGFloat) {
        cg.setLineWidth(width)
        cg.addPath(UIBezierPath(roundedRect: rect, cornerRadius: radius).cgPath)
        cg.strokePath()
    }

    private static func starPath(center: CGPoint, outer: CGFloat, inner: CGFloat) -> CGPath {
        let path = UIBezierPath()
        for index in 0..<10 {
            let radius = index.isMultiple(of: 2) ? outer : inner
            let angle = -CGFloat.pi / 2 + CGFloat(index) * CGFloat.pi / 5
            let point = CGPoint(x: center.x + radius * cos(angle), y: center.y + radius * sin(angle))
            if index == 0 {
                path.move(to: point)
            } else {
                path.addLine(to: point)
            }
        }
        path.close()
        return path.cgPath
    }
}
