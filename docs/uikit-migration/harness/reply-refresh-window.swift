// 仓库根目录运行：
// swiftc Sources/TiebaNative/UI/ListKit/TiebaRowRemeasureWindow.swift \
//   docs/uikit-migration/harness/reply-refresh-window.swift -o /tmp/reply-refresh-window && /tmp/reply-refresh-window
@main
enum ReplyRefreshWindowRegression {
  static func main() {
    func check(count: Int, visible: [Int], expected: Range<Int>) {
      let window = tiebaRowRemeasureWindow(count: count, visibleItems: visible)
      precondition(Array(window) == Array(expected), "count=\(count) visible=\(visible) window=\(window)")
    }

    // 2.2.0.15 的崩溃现场：新快照剩 16 行，UIKit 仍报告旧快照的第 25…31 行。
    check(count: 16, visible: Array(25...31), expected: 0..<9)
    check(count: 16, visible: [31, 14, 13, 25], expected: 9..<16)
    check(count: 32, visible: [16, 12], expected: 8..<21)
    check(count: 16, visible: [], expected: 0..<9)
    check(count: 2, visible: [], expected: 0..<2)
    check(count: 0, visible: [2], expected: 0..<0)
    print("PASS: reply refresh remeasurement windows")
  }
}
