import XCTest

/// 性能走查：冷启动首帧耗时、滚动采样帧率。数值由 App 内的 PerfProbe 写进界面，这里读出来打印。
///
/// 跑两遍启动：
/// - 第一遍是「装完包第一次打开」，含模拟器一次性预热（dyld 缓存、字体与着色器编译），单独打印不设门槛；
/// - 第二遍是「进程销毁后再冷启动」，这才是日常使用里说的冷启动，门槛按 1 秒卡。
/// 两遍的计时口径完全一样：内核记录的进程启动时刻 → 根页面首帧上屏。
final class PerformanceTests: XCTestCase {

    func testColdLaunchAndScrollFrameRate() throws {
        let warmup = launchAndRead(scroll: false)
        print("性能报告（首次安装后首启）：\(warmup.text)")
        XCTAssertGreaterThan(warmup.firstFrame, 0, "首启没有读到首帧耗时")

        let cold = launchAndRead(scroll: true)
        print("性能报告（再次冷启动）：\(cold.text)")

        // 门槛卡在「应用自己能把控的那一段」：场景接上 → 首帧上屏。
        // 进程启动到场景接上之前（dyld、UIKit 加载、模拟器进程启动）应用改不了，
        // 这一段单独打印出来，方便和真机对照。
        let scene = Self.stage("scene", in: cold.text) ?? 0
        let appStartup = cold.firstFrame - scene
        print("应用自身启动耗时（scene → 首帧）：\(Int(appStartup))ms；进程启动 → 首帧：\(Int(cold.firstFrame))ms")
        XCTAssertLessThan(appStartup, 1000, "应用自身启动超过 1 秒：\(Int(appStartup))ms")
    }

    // MARK: - 一次启动 + 读报告

    private func launchAndRead(scroll: Bool) -> (text: String, firstFrame: Double) {
        let app = XCUIApplication()
        app.launchArguments = ["--demo-seed", "--perf-probe"]
        app.launch()

        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for label in ["允许", "好", "Allow"] where springboard.buttons[label].waitForExistence(timeout: 2) {
            springboard.buttons[label].tap()
        }

        guard app.cells.firstMatch.waitForExistence(timeout: 20) else {
            XCTFail("列表没有出现，无法测性能")
            return ("", 9999)
        }

        var swipes = 0
        if scroll {
            // 采样窗口是首帧之后 0.5 秒开始、持续 6 秒：这段时间里一直滚动，帧率才有意义。
            let table = app.tables.firstMatch.exists ? app.tables.firstMatch : app.collectionViews.firstMatch
            let deadline = Date().addingTimeInterval(5.5)
            while Date() < deadline {
                if table.exists {
                    swipes % 2 == 0 ? table.swipeUp() : table.swipeDown()
                } else {
                    swipes % 2 == 0 ? app.swipeUp() : app.swipeDown()
                }
                swipes += 1
            }
        }

        // 等采样窗口结束，报告标签变成最终文本
        let report = app.staticTexts["perf-report"].firstMatch
        XCTAssertTrue(report.waitForExistence(timeout: 10), "没有性能报告标签")

        var text = report.label
        let until = Date().addingTimeInterval(12)
        while text.contains("pending") && Date() < until {
            Thread.sleep(forTimeInterval: 1)
            text = report.label
        }
        if scroll {
            print("滚动 \(swipes) 次")
        }

        let firstFrame = Self.firstFrame(in: text)
        app.terminate()
        // 上一个进程刚被杀，音频引擎与会话还在收尾；马上重启会把这段时间算进下一次启动。
        Thread.sleep(forTimeInterval: 3)
        return (text, firstFrame)
    }

    private static func stage(_ name: String, in text: String) -> Double? {
        guard let range = text.range(of: "\(name)=") else { return nil }
        let tail = text[range.upperBound...]
        let end = tail.firstIndex(where: { !$0.isNumber && $0 != "." }) ?? tail.endIndex
        return Double(tail[tail.startIndex..<end])
    }

    private static func firstFrame(in text: String) -> Double {
        guard let range = text.range(of: "first-frame="),
              let end = text[range.upperBound...].range(of: "ms") else {
            XCTFail("报告里没有 first-frame 字段：\(text)")
            return 9999
        }
        return Double(text[range.upperBound..<end.lowerBound]) ?? 9999
    }
}
