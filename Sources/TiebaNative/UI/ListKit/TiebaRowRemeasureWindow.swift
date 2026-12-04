/// 本次布局允许在主线程补测的行。首帧取开头几行，滚动时取可见行及其两侧缓冲。
func tiebaRowRemeasureWindow(count: Int, visibleItems: [Int]) -> Range<Int> {
  let rows = 0..<count
  // 应用新快照期间，UIKit 可能仍返回上一页的可见下标。
  let visible = visibleItems.lazy.filter(rows.contains)
  guard let first = visible.min(), let last = visible.max() else {
    return rows.prefix(9)
  }
  let buffer = 4
  let start = max(first - buffer, 0)
  let end = last + min(buffer + 1, count - last)
  return start..<end
}
