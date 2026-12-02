// 从 TiebaPhotoBrowser.swift 拆出（H10 千行文件拆分）：浏览会话（转场与手势状态机）。
// 纯搬运：整类型逐字搬走。

import JXPhotoBrowser
import Nuke
import UIKit

@MainActor
final class TiebaPhotoBrowserSession: NSObject, @preconcurrency JXPhotoBrowserDelegate {
  let items: [TiebaPhotoItem]
  let initialIndex: Int
  let contextTitle: String?
  private var openingTask: Task<Void, Never>?
  private var loadingButton: UIButton?
  private var openingImage: TiebaPhotoBrowserImageLoader.Original?
  private var hasAppeared = false
  private weak var host: UIViewController?
  private(set) var browser: TiebaPhotoBrowserViewController?
  private let actions = TiebaPhotoBrowserActionController()

  private let transitionFrame: CGRect?
  /// 初始页以外的退出重算查询（见 SourceFrameProvider）；nil = 只认初始页几何。
  private let sourceFrameProvider: TiebaPhotoBrowser.SourceFrameProvider?
  /// 展示完成回调（见 TiebaPhotoBrowser.present）；触发一次后即清空。
  private var onPresented: (@MainActor @Sendable () -> Void)?
  /// 关闭回调（见 TiebaPhotoBrowser.present）；触发一次即丢（会话随即释放）。
  private var onClose: (@MainActor @Sendable () -> Void)?
  private var sourceThumbnailView: UIImageView?
  /// 安装时的替身几何：翻回初始页且宿主算不出当前矩形时恢复。
  private var sourceThumbnailInitialFrame: CGRect?
  private let prefetcher = ImagePrefetcher(
    pipeline: TiebaNuke.pipeline, destination: .diskCache, maxConcurrentRequestCount: 2
  )
  private var chrome: TiebaPhotoBrowserChromeOverlay?
  private var chromeVisible = true
  private var didFinish = false

  init(
    items: [TiebaPhotoItem],
    initialIndex: Int,
    transition: TiebaPhotoTransition,
    sourceFrameProvider: TiebaPhotoBrowser.SourceFrameProvider?,
    onClose: (@MainActor @Sendable () -> Void)?,
    onPresented: (@MainActor @Sendable () -> Void)?,
    host: UIViewController
  ) {
    self.items = items
    self.initialIndex = initialIndex
    self.host = host
    self.contextTitle = transition.contextTitle
    self.transitionFrame = transition.frame
    self.sourceFrameProvider = sourceFrameProvider
    self.onClose = onClose
    self.onPresented = onPresented
    super.init()
  }

  // MARK: 启动 / 收尾

  func start() -> Bool {
    guard let host else { return false }
    // UIViewController.view 在 Swift 里是隐式解包可选：显式标注类型避免
    // `host.view.window` 被推成 Optional 链。
    guard host.view.tiebaIsOnScreen else { return false }
    let item = items[initialIndex]
    openingTask = Task { [weak self] in
      do {
        let original = try await TiebaPhotoBrowserImageLoader.original(item)
        guard !Task.isCancelled, let self else { return }
        self.removeLoadingButton()
        guard let host = self.host, host.view.tiebaIsOnScreen, TiebaTopViewController.find() === host else {
          self.finish()
          return
        }
        let sourceFrame: CGRect?
        if let provider = self.sourceFrameProvider {
          guard let rect = provider(self.initialIndex) else { self.finish(); return }
          sourceFrame = rect
        } else {
          sourceFrame = self.transitionFrame
        }
        self.openingImage = original
        self.present(from: host, frame: sourceFrame, image: original.container.image)
      } catch {
        guard !Task.isCancelled, let self else { return }
        if let host = self.host, host.view.tiebaIsOnScreen, TiebaTopViewController.find() === host {
          TiebaToast.show("原图加载失败，点图片重试", success: false)
        }
        self.finish()
      }
    }
    // 内存命中时直接放大，慢请求才显示可取消的加载提示。
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
      guard let self, !self.didFinish, self.browser == nil, let host = self.host,
            host.view.tiebaIsOnScreen, TiebaTopViewController.find() === host else { return }
      let button = UIButton(type: .system)
      var config = UIButton.Configuration.filled()
      config.title = "加载原图中 · 取消"
      config.imagePadding = 8
      config.showsActivityIndicator = true
      config.baseBackgroundColor = .darkGray
      config.baseForegroundColor = .white
      config.cornerStyle = .capsule
      button.configuration = config
      button.addAction(UIAction { [weak self] _ in self?.finish() }, for: .touchUpInside)
      button.translatesAutoresizingMaskIntoConstraints = false
      host.view.addSubview(button)
      NSLayoutConstraint.activate([
        button.centerXAnchor.constraint(equalTo: host.view.centerXAnchor),
        button.bottomAnchor.constraint(equalTo: host.view.safeAreaLayoutGuide.bottomAnchor, constant: -56),
      ])
      self.loadingButton = button
    }
    return true
  }

  private func removeLoadingButton() {
    loadingButton?.removeFromSuperview()
    loadingButton = nil
  }

  private func present(from host: UIViewController, frame: CGRect?, image: UIImage) {
    let browser = TiebaPhotoBrowserViewController()
    browser.delegate = self
    browser.initialIndex = initialIndex
    // 减少动态：直接无动画进出（旧查看器 reduceMotion 下也是瞬时开关）。
    browser.transitionType = UIAccessibility.isReduceMotionEnabled ? .none : .zoom
    browser.scrollDirection = .horizontal
    // 循环翻页至少要两张：单张会被循环虚拟数据源复制成 10 个同图页，滑一下只是
    // 同一张重载一次（长图尤其明显）。回弹拖动一并关掉——单张不该有左右位移。
    let hasMultipleItems = items.count > 1
    browser.isLoopingEnabled = hasMultipleItems
    browser.collectionView.bounces = hasMultipleItems
    browser.isDismissGestureEnabled = true
    browser.register(
      TiebaPhotoBrowserImageCell.self,
      forReuseIdentifier: TiebaPhotoBrowserImageCell.tiebaReuseIdentifier
    )
    browser.onDismissed = { [weak self] in self?.finish() }
    browser.onSafeAreaInsetsDidChange = { [weak self] insets in self?.actions.updatePillBottomInset(insets.bottom) }
    browser.onDidAppear = { [weak self] in
      guard let self else { return }
      self.hasAppeared = true
      self.openingImage = nil
      self.sourceThumbnailView?.image = nil
      (self.browser?.visibleCell() as? TiebaPhotoBrowserImageCell)?.startPendingGIF()
      self.prefetchNeighbors(of: self.browser?.pageIndex ?? self.initialIndex)
      // 展示完成回调只发一次（viewDidAppear 在转场动画结束后才到）。
      let presented = self.onPresented
      self.onPresented = nil
      presented?()
    }
    self.browser = browser

    installSourceThumbnail(hostView: host.view, frame: frame, image: image)
    let chrome = TiebaPhotoBrowserChromeOverlay(title: contextTitle)
    chrome.onClose = { [weak self] in self?.browser?.dismissSelf() }
    chrome.onAction = { [weak self] action in
      guard let self, let browser = self.browser else { return }
      self.perform(action, index: browser.pageIndex, cell: browser.visibleCell() as? TiebaPhotoBrowserImageCell)
    }
    chrome.onPageChanged = { [weak self] index in self?.prefetchNeighbors(of: index) }
    browser.addOverlay(chrome)
    self.chrome = chrome

    let pillHost: UIView = browser.view
    actions.presenter = browser
    actions.attach(to: pillHost)

    browser.present(from: host)
    // 防御：宿主已在转场中/被别的 present 抢占时 UIKit 会丢弃本次展示，
    // 此时不会有 viewDidDisappear 回调 → 静态会话永不释放（后续 present
    // 全被拒）。下一 runloop 校验 present 链，未接上就按关闭收尾。
    DispatchQueue.main.async { [weak self] in
      guard let self, let browser = self.browser else { return }
      if browser.presentingViewController == nil && !browser.isBeingPresented {
        self.finish()
      }
    }
  }

  func dismiss(animated: Bool) {
    guard let browser else { finish(); return }
    if !animated {
      // 关掉转场代理，让 UIKit 走无动画拆除（reduceMotion 直关路径）。
      browser.transitioningDelegate = nil
      browser.transitionType = .none
    }
    browser.dismissSelf()
  }

  private func finish() {
    guard !didFinish else { return }
    didFinish = true
    sourceThumbnailView?.removeFromSuperview()
    sourceThumbnailView = nil
    openingTask?.cancel()
    openingTask = nil
    removeLoadingButton()
    openingImage = nil
    prefetcher.stopPrefetching()
    browser = nil
    // 关闭回调（宿主恢复打开期间暂停的状态）：与旧 onEvent 同时点、同线程（主）。
    let close = onClose
    onClose = nil
    close?()
    TiebaPhotoBrowser.sessionDidFinish()
  }

  private func installSourceThumbnail(hostView: UIView, frame: CGRect?, image: UIImage) {
    guard let window = hostView.window, let frame, !frame.isNull, !frame.isInfinite,
          frame.width >= 2, frame.height >= 2 else { return }
    let source = UIImageView(frame: hostView.convert(frame, from: nil))
    source.image = image
    source.contentMode = .scaleAspectFill
    source.clipsToBounds = true
    source.layer.cornerRadius = Self.cornerRadius(at: frame, in: window)
    source.layer.cornerCurve = .continuous
    source.isHidden = true
    hostView.addSubview(source)
    sourceThumbnailView = source
    sourceThumbnailInitialFrame = source.frame
  }

  private static func imageView(matching rect: CGRect, in window: UIWindow) -> UIImageView? {
    let center = CGPoint(x: rect.midX, y: rect.midY)
    return bestImageView(in: window) { _, frame in
      guard abs(frame.width - rect.width) <= 2, abs(frame.height - rect.height) <= 2 else {
        return nil
      }
      return -hypot(frame.midX - center.x, frame.midY - center.y)
    }
  }

  /// 转场起点的圆角（10-10）：找窗口里与该矩形同尺寸的图片视图，再沿父链找**最近一个
  /// 真的在裁剪且圆角非 0** 的视图 —— 圆角常常挂在容器上（图片视图自己 masksToBounds
  /// 为 false），只读图片视图本身会漏掉。
  /// 找不到 / 全为 0 → 0（矩形本来就不是圆角图，方角就是正确起手形）。
  private static func cornerRadius(at rect: CGRect, in window: UIWindow) -> CGFloat {
    guard let view = imageView(matching: rect, in: window) else { return 0 }
    var current: UIView? = view
    var unclipped: CGFloat = 0
    while let candidate = current {
      let radius = candidate.layer.cornerRadius
      if radius > 0 {
        if candidate.clipsToBounds { return radius }
        // 列表行/回复格的圆角是**烘焙进位图**的：图片视图自己 clipsToBounds = false，
        // 只留 cornerRadius 给占位底色（见 TiebaPostRowView 的挂图注释）。
        // 视觉上那张图就是圆角的，所以这里要记下来当兜底 —— 否则转场终点是方角，
        // 落地那一帧真缩略图的四角才"啪"地补上。
        if unclipped == 0 { unclipped = radius }
      }
      current = candidate.superview
    }
    return unclipped
  }

  /// 遍历窗口层级里可见、有图、尺寸非空的图片视图，交给 score 打分取最大者
  /// （score 返回 nil = 不合格）。窗口树数百个视图，present 一次的量级。
  private static func bestImageView(
    in window: UIWindow,
    score: (UIImageView, CGRect) -> CGFloat?
  ) -> UIImageView? {
    var best: (view: UIImageView, score: CGFloat)?
    func walk(_ view: UIView) {
      for sub in view.subviews where !sub.isHidden && sub.alpha > 0.01 {
        if let imageView = sub as? UIImageView, imageView.image != nil, !imageView.bounds.isEmpty,
           let value = score(imageView, sub.convert(sub.bounds, to: window)),
           best == nil || value > best!.score {
          best = (imageView, value)
        }
        walk(sub)
      }
    }
    walk(window)
    return best?.view
  }

  static func displayScale(for view: UIView) -> CGFloat {
    if let scale = view.window?.screen.scale, scale > 0 { return scale }
    let traitScale = view.traitCollection.displayScale
    return traitScale > 0 ? traitScale : 1
  }

  private func prefetchNeighbors(of index: Int) {
    prefetcher.stopPrefetching()
    guard items.count > 1 else { return }
    let neighbors = Set([(index + items.count - 1) % items.count, (index + 1) % items.count])
    prefetcher.startPrefetching(with: neighbors.map {
      TiebaNuke.secureURL(items[$0].originUrl ?? items[$0].url)
    })
  }

  private func perform(_ action: TiebaPhotoBrowserAction, index: Int, cell: TiebaPhotoBrowserImageCell?) {
    guard items.indices.contains(index) else { return }
    actions.perform(action: action, url: cell?.displayedURL ?? items[index].originUrl ?? items[index].url)
  }

  // MARK: JXPhotoBrowserDelegate

  func numberOfItems(in browser: JXPhotoBrowserViewController) -> Int {
    items.count
  }

  func photoBrowser(
    _ browser: JXPhotoBrowserViewController,
    cellForItemAt index: Int,
    at indexPath: IndexPath
  ) -> JXPhotoBrowserAnyCell {
    let cell = browser.dequeueReusableCell(
      withReuseIdentifier: TiebaPhotoBrowserImageCell.tiebaReuseIdentifier,
      for: indexPath
    )
    if let imageCell = cell as? TiebaPhotoBrowserImageCell {
      imageCell.onSingleTap = { [weak self] in self?.toggleChrome() }
      imageCell.onMenuAction = { [weak self, weak imageCell] action in
        self?.perform(action, index: index, cell: imageCell)
      }
      imageCell.onLoadFailed = { [weak self] in self?.actions.showTransientFailure("图片加载失败") }
      imageCell.onDismissInteractionChange = { [weak self] interacting in
        self?.handleDismissInteraction(interacting)
      }
    }
    return cell
  }

  func photoBrowser(
    _ browser: JXPhotoBrowserViewController,
    willDisplay cell: JXPhotoBrowserAnyCell,
    at index: Int
  ) {
    guard let imageCell = cell as? TiebaPhotoBrowserImageCell,
          items.indices.contains(index) else { return }
    imageCell.configure(
      item: items[index],
      containerSize: browser.view.bounds.size,
      original: index == initialIndex ? openingImage : nil,
      deferGIFPlayback: !hasAppeared && index == initialIndex
    )
  }

  func photoBrowser(
    _ browser: JXPhotoBrowserViewController,
    didEndDisplaying cell: JXPhotoBrowserAnyCell,
    at index: Int
  ) {
    (cell as? TiebaPhotoBrowserImageCell)?.cancelLoading()
  }

  /// Zoom 转场源视图：**转场当下**向宿主现算当前图的窗口矩形（翻页后 / 列表揭示
  /// 移位后都认最新几何）；算不到、且是初始页才退回安装时快照。
  ///
  /// ⚠️ 初始页原来恒用安装时矩形：揭示移位（展示后 0.35s 滚列表）没落定、或期间
  /// 列表又动过，大图就会飞回"原位置隔壁"再闪回真缩略图（真机实证）。
  /// 其余页算不到 → nil，框架降级 Fade（绝不能退回被点图的矩形：那会飞回错误的图）。
  func photoBrowser(_ browser: JXPhotoBrowserViewController, thumbnailViewAt index: Int) -> UIView? {
    guard let thumbnail = sourceThumbnailView else { return nil }
    if let container = thumbnail.superview,
       let rect = sourceFrameProvider?(index),
       rect.origin.x.isFinite, rect.origin.y.isFinite,
       rect.width.isFinite, rect.height.isFinite,
       rect.width >= 2, rect.height >= 2 {
      thumbnail.frame = container.convert(rect, from: nil)
      return thumbnail
    }
    guard index == initialIndex, let frame = sourceThumbnailInitialFrame else { return nil }
    thumbnail.frame = frame
    return thumbnail
  }

  /// 有意覆盖为"恒隐藏"：临时视图只是转场几何/图像载体，屏上真缩略图由原生
  /// 列表持有（Modal 底下本来就在，无需揭示）。默认实现会在转场时显隐该视图——
  /// 列表已滚动时会在错误位置露出重复缩略图。
  func photoBrowser(_ browser: JXPhotoBrowserViewController, setThumbnailHidden hidden: Bool, at index: Int) {
    sourceThumbnailView?.isHidden = true
  }

  private func toggleChrome() {
    chromeVisible.toggle()
    chrome?.setVisible(chromeVisible, animated: true)
  }

  private func handleDismissInteraction(_ interacting: Bool) {
    chrome?.setVisible(!interacting && chromeVisible, animated: true)
  }
}
