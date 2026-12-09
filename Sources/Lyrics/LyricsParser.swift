import Foundation

/// 一行歌词。`time` 为空表示没有时间戳（纯文本歌词）。
struct LyricsLine {
    let time: TimeInterval?
    let text: String
}

/// LRC 解析：支持 `[mm:ss.xx]文本`、一行多个时间戳，以及 `[ti:]` 这类元信息标签。
enum LyricsParser {

    static func parse(_ raw: String) -> [LyricsLine] {
        var timed: [LyricsLine] = []
        var untimed: [LyricsLine] = []

        for rawLine in raw.components(separatedBy: .newlines) {
            var remainder = rawLine.trimmingCharacters(in: .whitespaces)
            guard !remainder.isEmpty else { continue }

            var times: [TimeInterval] = []
            while remainder.hasPrefix("["), let close = remainder.firstIndex(of: "]") {
                let start = remainder.index(after: remainder.startIndex)
                let tag = String(remainder[start..<close])
                remainder = String(remainder[remainder.index(after: close)...])
                if let time = parseTime(tag) {
                    times.append(time)
                }
            }

            let text = remainder.trimmingCharacters(in: .whitespaces)
            if times.isEmpty {
                // 只有标签没有文字的是元信息行（[ar:...]），直接跳过。
                guard !text.isEmpty else { continue }
                untimed.append(LyricsLine(time: nil, text: text))
            } else {
                for time in times {
                    timed.append(LyricsLine(time: time, text: text))
                }
            }
        }

        guard !timed.isEmpty else { return untimed }
        return timed.sorted { ($0.time ?? 0) < ($1.time ?? 0) }
    }

    private static func parseTime(_ tag: String) -> TimeInterval? {
        let parts = tag.split(separator: ":")
        guard parts.count == 2, let minutes = Double(parts[0]) else { return nil }
        guard let seconds = Double(parts[1].replacingOccurrences(of: ",", with: ".")) else { return nil }
        return minutes * 60 + seconds
    }
}
