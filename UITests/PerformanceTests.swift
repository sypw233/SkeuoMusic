import XCTest

/// 性能走查：冷启动首帧耗时、滚动采样帧率。数值由 App 内的 PerfProbe 写进界面，这里读出来打印。
final class PerformanceTests: XCTestCase {

    func testColdLaunchAndScrollFrameRate() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--demo-seed", "--perf-probe"]
        app.launch()

        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for label in ["允许", "好", "Allow"] where springboard.buttons[label].waitForExistence(timeout: 2) {
            springboard.buttons[label].tap()
        }

        guard app.cells.firstMatch.waitForExistence(timeout: 20) else {
            return XCTFail("列表没有出现，无法测性能")
        }

        // 采样窗口是首帧之后 0.5 秒开始、持续 6 秒：这段时间里一直滚动，帧率才有意义。
        let table = app.tables.firstMatch.exists ? app.tables.firstMatch : app.collectionViews.firstMatch
        let deadline = Date().addingTimeInterval(5.5)
        var swipes = 0
        while Date() < deadline {
            if table.exists {
                swipes % 2 == 0 ? table.swipeUp() : table.swipeDown()
            } else {
                swipes % 2 == 0 ? app.swipeUp() : app.swipeDown()
            }
            swipes += 1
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
        print("性能报告：\(text)（滚动 \(swipes) 次）")

        // 解析 first-frame
        if let range = text.range(of: "first-frame="),
           let end = text[range.upperBound...].range(of: "ms") {
            let value = Double(text[range.upperBound..<end.lowerBound]) ?? 9999
            XCTAssertLessThan(value, 1000, "冷启动首帧超过 1 秒：\(value)ms")
        } else {
            XCTFail("报告里没有 first-frame 字段：\(text)")
        }
    }
}
