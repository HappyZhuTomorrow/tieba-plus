// 图片查看器的单会话入口。点图直接放大行内预览，原图由菜单按需加载。
import JXPhotoBrowser
import Nuke
import UIKit

// MARK: - 对外门面（TiebaListView 等原生调用方使用）

/// 原生大图查看器门面。展示入口全部可从任意线程调用（内部自行切主线程）。
public enum TiebaPhotoBrowser {
  /// 当前会话（delegate 是 weak，必须由这里强持有到关闭完成）。
  nonisolated(unsafe) private static var activeSession: TiebaPhotoBrowserSession?

  /// 退出/转场时按“查看器页号”现算源图窗口矩形的查询（多图来源传入；单图/头像不传）。
  /// @MainActor：只有 JXPhotoBrowser 转场回调（主线程）会调用它。
  public typealias SourceFrameProvider = @MainActor @Sendable (Int) -> CGRect?

  /// 展示查看器。
  /// - Parameters:
  ///   - items: 值类型图片项（TiebaPhotoItem；调用方从行模型直构，不经字典编组）。
  ///   - initialIndex: 初始页（越界自动 clamp）
  ///   - transition: 转场起点（源图片视图窗口坐标 + 顶栏上下文标题）
  ///   - sourceImage: 点击时正在显示的图片，供放大转场和全屏首帧复用。
  ///   - sourceFrameProvider: 初始页以外的退出重算（多图行必须传，否则翻页后
  ///     退出退化为 Fade）；返回该页源图当前窗口矩形，拿不到返回 nil。
  ///   - onClose: 查看器完全关闭后的主线程回调（只回调一次），宿主用它恢复打开
  ///     期间暂停的状态（如列表预取）。
  ///   - onPresented: 转场展示完成（viewDidAppear，Zoom 动画结束/Reduce Motion
  ///     直显）后的主线程回调，只回调一次；宿主用它做展示后才该发生的收尾
  ///     （如列表揭示移位），不要用固定时长近似。
  /// - Returns: 是否受理。items 为空 / 已有会话 / 找不到宿主 VC → false。
  /// - Note: 非主线程调用时返回值语义为"请求已入队"，会话创建结果不回落。
  @discardableResult
  public static func present(
    items: [TiebaPhotoItem],
    initialIndex: Int,
    transition: TiebaPhotoTransition,
    sourceImage: UIImage? = nil,
    sourceFrameProvider: SourceFrameProvider? = nil,
    onClose: (@MainActor @Sendable () -> Void)? = nil,
    onPresented: (@MainActor @Sendable () -> Void)? = nil
  ) -> Bool {
    guard !items.isEmpty else { return false }
    let index = max(0, min(initialIndex, items.count - 1))
    // items/transition 都是 Sendable 值类型：present 允许任意线程调用，主线程
    // 闭包只带值，不再有字典跨隔离域（旧 [String: Any] 入参已删）。
    if Thread.isMainThread {
      return startSession(
        items: items,
        initialIndex: index,
        transition: transition,
        sourceImage: sourceImage,
        sourceFrameProvider: sourceFrameProvider,
        onClose: onClose,
        onPresented: onPresented
      )
    }
    DispatchQueue.main.async {
      _ = startSession(
        items: items,
        initialIndex: index,
        transition: transition,
        sourceImage: sourceImage,
        sourceFrameProvider: sourceFrameProvider,
        onClose: onClose,
        onPresented: onPresented
      )
    }
    return true
  }

  // MARK: 内部

  private static func startSession(
    items: [TiebaPhotoItem],
    initialIndex: Int,
    transition: TiebaPhotoTransition,
    sourceImage: UIImage?,
    sourceFrameProvider: SourceFrameProvider?,
    onClose: (@MainActor @Sendable () -> Void)?,
    onPresented: (@MainActor @Sendable () -> Void)?
  ) -> Bool {
    guard activeSession == nil else { return false }
    // 会话是 @MainActor（见类注释）：present 允许任意线程调用，这里用
    // assumeIsolated 把"startSession 只在主线程执行"的既有契约显式化（调用方
    // 要么已在主线程、要么经 DispatchQueue.main 派发）；捕获的 items/transition
    // 都是 Sendable 值类型，host 在闭包内取，不产生跨域发送。
    return MainActor.assumeIsolated {
      guard let host = TiebaTopViewController.find() else { return false }
      let session = TiebaPhotoBrowserSession(
        items: items,
        initialIndex: initialIndex,
        transition: transition,
        sourceImage: sourceImage,
        sourceFrameProvider: sourceFrameProvider,
        onClose: onClose,
        onPresented: onPresented,
        host: host
      )
      guard session.start() else { return false }
      activeSession = session
      return true
    }
  }

  /// 会话关闭完成回调（由 session 调用；只清静态强引用）。
  static func sessionDidFinish() {
    activeSession = nil
  }
}
