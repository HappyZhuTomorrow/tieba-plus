// 从 TiebaPhotoBrowser.swift 拆出（H10 千行文件拆分）：浏览器控制器 + 图片格 + 其扩展。
// 纯搬运：整类型逐字搬走。

import JXPhotoBrowser
import Nuke
import UIKit

final class TiebaPhotoBrowserViewController: JXPhotoBrowserViewController {
  var onDismissed: (() -> Void)?
  var onSafeAreaInsetsDidChange: ((UIEdgeInsets) -> Void)?
  /// 进场转场完成（进场黑底的撤除时机）。
  var onDidAppear: (() -> Void)?
  private var didReportDismiss = false

  /// 状态栏：旧查看器经 TiebaNative.setModalStatusBarHidden(true) 隐藏；
  /// 这里 VC 级直接接管（overFullScreen 需显式声明捕获状态栏外观）。
  override var prefersStatusBarHidden: Bool { true }
  override var preferredStatusBarUpdateAnimation: UIStatusBarAnimation { .fade }

  override func viewDidLoad() {
    super.viewDidLoad()
    modalPresentationCapturesStatusBarAppearance = true
    // [按上游调参] 交互式下拉关闭的判据与收尾：Vendor 只留旋钮（它不能反向依赖本模块），
    // 值在这里从 TiebaMotionSpec 注入 —— 全仓手感参数只有一份出处。
    //   判据：速度 > 1000pt/s 或进度 > 0.2（上游 NavigationContainer.swift:285）；
    //   收尾：clamp(0.05…0.2, |距离/速度|)（上游 NavigationTransitionCoordinator.swift:333）；
    //   无速度时的归位弹簧用"关闭档" 5 / 900 / 124（上游 ResizableSheetComponent.swift:641）。
    dismissVelocityThreshold = TiebaMotionSpec.Transition.dismissVelocityThreshold
    dismissProgressThreshold = TiebaMotionSpec.Transition.dismissProgressThreshold
    dismissSettleDurationRange = TiebaMotionSpec.Transition.settleMinDuration ... TiebaMotionSpec.Transition.settleMaxDuration
    dismissSettleSpringDuration = TiebaAnimationDuration.springMass
    dismissSettleMass = TiebaMotionSpec.Spring.closeMass
    dismissSettleStiffness = TiebaMotionSpec.Spring.closeStiffness
    dismissSettleDamping = TiebaMotionSpec.Spring.closeDamping
  }

  override func viewSafeAreaInsetsDidChange() {
    super.viewSafeAreaInsetsDidChange()
    onSafeAreaInsetsDidChange?(view.safeAreaInsets)
  }

  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    onDidAppear?()
  }

  override func viewDidDisappear(_ animated: Bool) {
    super.viewDidDisappear(animated)
    reportDismissIfNeeded()
  }

  override func dismiss(animated flag: Bool, completion: (() -> Void)?) {
    super.dismiss(animated: flag) { [weak self] in
      completion?()
      self?.reportDismissIfNeeded()
    }
  }

  private func reportDismissIfNeeded() {
    guard !didReportDismiss else { return }
    guard isBeingDismissed || presentingViewController == nil else { return }
    didReportDismiss = true
    onDismissed?()
  }
}

// MARK: - Cell（JXZoomImageCell 子类 + Nuke 两级加载 + 长按菜单）

final class TiebaPhotoBrowserImageCell: JXZoomImageCell {
  static let tiebaReuseIdentifier = "TiebaPhotoBrowserImageCell"
  /// 长图阅读模式的缩放上限（fit-width 需要超过默认 3.0；见 applyLongImageFit）。
  private static let longImageMaximumZoom: CGFloat = 12

  var onSingleTap: (() -> Void)?
  var onMenuAction: ((TiebaPhotoBrowserAction) -> Void)?
  var onOriginalLoaded: ((URL) -> Void)?
  var onLoadFailed: (() -> Void)?
  var onDismissInteractionChange: ((Bool) -> Void)?

  private let spinner = UIActivityIndicatorView(style: .large)
  private var loadTask: Task<Void, Never>?
  private let noPreviewLabel = UILabel()
  private var pendingGIF: TiebaPhotoBrowserImageLoader.LoadedImage?
  private var item: TiebaPhotoItem?
  private enum Quality { case preview, loadingOriginal, original }
  private var quality = Quality.preview
  private(set) var originalActionURL: URL?
  private var wantsLongFit = false
  private var longFitApplied = false
  private var isApplyingLongFit = false
  /// 上次长图 fit 对应的容器尺寸（框架在尺寸变化时把缩放回位，长图要按新宽重做）
  private var longFitBoundsSize: CGSize = .zero

  override init(frame: CGRect) {
    super.init(frame: frame)
    commonSetup()
  }

  required init?(coder: NSCoder) {
    super.init(coder: coder)
    commonSetup()
  }

  private func commonSetup() {
    backgroundColor = .clear
    contentView.backgroundColor = .clear
    spinner.color = .white
    spinner.hidesWhenStopped = true
    spinner.translatesAutoresizingMaskIntoConstraints = false
    contentView.addSubview(spinner)
    NSLayoutConstraint.activate([
      spinner.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
      spinner.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
    ])
    noPreviewLabel.text = "暂无预览，可在右下角菜单加载原图"
    noPreviewLabel.font = .preferredFont(forTextStyle: .footnote)
    noPreviewLabel.textColor = .lightGray
    noPreviewLabel.textAlignment = .center
    noPreviewLabel.numberOfLines = 0
    noPreviewLabel.isHidden = true
    noPreviewLabel.translatesAutoresizingMaskIntoConstraints = false
    contentView.addSubview(noPreviewLabel)
    NSLayoutConstraint.activate([
      noPreviewLabel.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
      noPreviewLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
      noPreviewLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
    ])
    NotificationCenter.default.addObserver(self, selector: #selector(inlineGIFDidLoad(_:)),
                                           name: TiebaNuke.inlineGIFDidLoad, object: nil)
    // 长按菜单挂整个 Cell（页面铺满，任意位置长按都出菜单；与旧查看器
    // TiebaPhotoContextMenu(previewEnabled:false) 的交互范围一致）。
    addInteraction(UIContextMenuInteraction(delegate: self))

    // 单击：框架那只 singleTapGesture 是裸 UITapGestureRecognizer（按住多久都算 tap，
    // 长按菜单弹出后抬手会再触发一次 → chrome 闪一下）。这里禁用框架那只，改用
    // TiebaMultiIntentGestureRecognizer 的 .tapOnly 瘦模式（只产 singleTap；双击仍归框架
    // doubleTapGesture 管缩放）；maximumTapDuration 0.15s 就是原来 TiebaUniversalTapRecognizer 的上限。
    // 单击语义不变：handleSingleTap 覆写 → onSingleTap?()（切 chrome 显隐，不是关闭）。
    singleTapGesture.isEnabled = false
    let singleTap = TiebaMultiIntentGestureRecognizer(target: nil, action: nil)
    singleTap.mode = .tapOnly
    singleTap.maximumTapDuration = 0.15
    singleTap.onIntent = { [weak self] intent in
      guard case .singleTap = intent else { return }
      self?.onSingleTap?()
    }
    singleTap.require(toFail: doubleTapGesture)
    scrollView.addGestureRecognizer(singleTap)
  }

  override func prepareForReuse() {
    super.prepareForReuse()
    cancelLoading()
    wantsLongFit = false
    longFitApplied = false
    spinner.stopAnimating()
  }

  // MARK: 配置 / 加载

  func configure(
    item: TiebaPhotoItem,
    containerSize: CGSize,
    thumbnail: UIImage?,
    viewedOriginalURL: URL?
  ) {
    cancelLoading()
    self.item = item
    wantsLongFit = item.isLongImage(in: containerSize)
    longFitApplied = false
    contentSizeHint = item.width > 0 && item.height > 0
      ? CGSize(width: item.width, height: item.height) : nil
    scrollView.setZoomScale(scrollView.minimumZoomScale, animated: false)
    scrollView.maximumZoomScale = 5
    doubleTapZoomScale = 3
    imageView.image = thumbnail
    if thumbnail == nil { spinner.startAnimating() }
    applyLongImageFitIfNeeded()
    loadTask = Task { [weak self] in
      if let viewedOriginalURL,
         let cached = try? await TiebaPhotoBrowserImageLoader.loadImage(at: viewedOriginalURL, cacheOnly: true) {
        guard !Task.isCancelled else { return }
        self?.display(cached, isOriginal: true)
        return
      }
      guard !Task.isCancelled else { return }
      let preview = try? await TiebaPhotoBrowserImageLoader.preview(item, hasThumbnail: thumbnail != nil)
      guard !Task.isCancelled, let self else { return }
      if let preview {
        self.display(preview, isOriginal: preview.url == TiebaNuke.secureURL(item.originUrl ?? item.url))
      } else {
        self.spinner.stopAnimating()
        self.noPreviewLabel.isHidden = self.imageView.image != nil
      }
    }
  }

  func cancelLoading() {
    loadTask?.cancel()
    loadTask = nil
    item = nil
    pendingGIF = nil
    originalActionURL = nil
    quality = .preview
    noPreviewLabel.isHidden = true
    spinner.stopAnimating()
    stopGIFPlayback()
  }

  private func display(_ result: TiebaPhotoBrowserImageLoader.LoadedImage, isOriginal: Bool) {
    stopGIFPlayback()
    let isGIF = TiebaNuke.isGIFContainer(result.container)
    originalActionURL = isOriginal || isGIF ? result.url : nil
    quality = isOriginal ? .original : .preview
    noPreviewLabel.isHidden = true
    spinner.stopAnimating()
    // JXZoomImageCell 在捏合/放大状态下会保留当前缩放和偏移。
    imageView.image = result.container.image
    applyLongImageFitIfNeeded()
    pendingGIF = isGIF ? result : nil
    startGIFIfReady()
  }

  private func startGIFIfReady() {
    guard let gif = pendingGIF, let data = gif.container.data,
          imageView.bounds.width > 1, imageView.bounds.height > 1 else { return }
    pendingGIF = nil
    startGIFPlayback(data: data, identity: gif.url.absoluteString)
  }

  // 点击时，行内 GIF 可能只下载了封面。直接接过随后到达的动画，复用同一份字节。
  @objc private func inlineGIFDidLoad(_ note: Notification) {
    guard quality == .preview, let item, let url = note.object as? URL, url != originalActionURL,
          [item.animatedUrl, item.originUrl, item.previewURL].compactMap({ $0 }).map(TiebaNuke.secureURL).contains(url),
          let container = note.userInfo?["container"] as? ImageContainer else { return }
    loadTask?.cancel()
    display(.init(url: url, container: container), isOriginal: url == TiebaNuke.secureURL(item.originUrl ?? item.url))
  }

  func imageMenu() -> UIMenu {
    let title: String
    switch quality {
    case .preview: title = "加载原图"
    case .loadingOriginal: title = "正在加载原图"
    case .original: title = "已加载原图"
    }
    let menuURL = item?.url
    let action = UIAction(title: title, image: UIImage(systemName: "photo"),
                          attributes: quality == .preview ? [] : [.disabled]) { [weak self] _ in
      guard let self, self.item?.url == menuURL else { return }
      self.loadOriginal()
    }
    return TiebaPhotoBrowserAction.menu(loadOriginal: action) { [weak self] selected in
      guard let self, self.item?.url == menuURL else { return }
      self.onMenuAction?(selected)
    }
  }

  private func loadOriginal() {
    guard quality == .preview, let item else { return }
    loadTask?.cancel()
    quality = .loadingOriginal
    noPreviewLabel.isHidden = true
    spinner.startAnimating()
    loadTask = Task { [weak self] in
      do {
        let result = try await TiebaPhotoBrowserImageLoader.original(item)
        guard !Task.isCancelled, let self else { return }
        self.display(result, isOriginal: true)
        self.onOriginalLoaded?(result.url)
      } catch {
        guard !Task.isCancelled, let self else { return }
        self.quality = .preview
        self.spinner.stopAnimating()
        self.noPreviewLabel.isHidden = self.imageView.image != nil
        self.onLoadFailed?()
      }
    }
  }

  private let gifPlayer = TiebaGIFPlayer(inPhotoBrowser: true)

  /// 播放当前页的 GIF。帧尺寸**只降不升**（资源纪律）：目标 = min(展示像素, 源像素)。
  /// 源像素就是显示分辨率上限，重采样到更大只是白占内存；大图 GIF 随之按屏幕尺寸降采样。
  /// 缓冲窗 8 → 峰值内存 = 单帧 × 8。播放期间打开 suppressImageChangeForAnimation，
  /// 挡住每帧 image 赋值触发的布局重算。
  ///
  /// [修复 2026-10-06] 目标尺寸的单位是**像素**，不是点：TiebaGIFSource.resizedFrame 用
  /// format.scale = 1 出图（帧位图的像素数 = targetSize，见 TiebaGIFPlayer 里那条同名注释）。
  /// 这里原来传的是视图**点数**、再被 cg.width / scale 砍一刀 ⇒ 帧位图只有屏幕像素密度的
  /// 1/3（实测：240×240 的动图被解成 80×80，再铺满 1179px 宽的屏幕 = 14.7 倍放大），
  /// 而同位置的静态首帧是原生的 240×240（Nuke 不套处理器、不放大 = 4.9 倍放大）——
  /// 用户报的「点进去大图模式很糊」就是这 3 倍线性差（Gifu 时代查看器 shouldResizeFrames
  /// = false 走原生帧，换自研播放器时按点渲染才引入）。静态图解码档一字未动。
  /// 改后：目标 = 展示像素（视图点数 × 屏幕 scale），上界仍是源像素（只降不升）。
  private func startGIFPlayback(data: Data, identity: String?) {
    let view = self.imageView
    let scale = self.traitCollection.displayScale > 0 ? self.traitCollection.displayScale : 3
    var target = CGSize(width: view.bounds.width * scale, height: view.bounds.height * scale)
    if let cg = view.image?.cgImage, cg.width > 1, cg.height > 1 {
      target.width = min(target.width, CGFloat(cg.width))
      target.height = min(target.height, CGFloat(cg.height))
    }
    // 只有真的播起来了才抑制回调：数据不是 GIF 时保持正常布局链路。
    self.suppressImageChangeForAnimation = self.gifPlayer.play(
      data: data,
      into: view,
      targetSize: target,
      contentMode: .scaleAspectFit,
      frameBufferSize: 8,
      // [修复 R3-3] 这一帧刚由 Nuke 解好并上屏（见 apply 里 imageView.image = container.image），
      // 传给播放器当第 0 帧：省掉对同一张 GIF 的第二次首帧解码（大图首帧可达数百毫秒）。
      firstFrame: view.image,
      identity: identity
    )
  }

  /// 停止播放并真释放帧缓存、恢复布局钩子（换页/取消/复用共用）。
  private func stopGIFPlayback() {
    self.suppressImageChangeForAnimation = false
    self.gifPlayer.recycle()
  }

  /// - parameter gifIdentity: 动图档的稳定身份（08-08 的共享池键）。同一条 GIF 在
  ///   查看器与列表行里同时出现时共用一份解码帧；缩略图路径传 nil（不播）。
  private func applyLongImageFitIfNeeded() {
    guard wantsLongFit, !longFitApplied, !isApplyingLongFit,
          let image = imageView.image, image.size.width > 1, image.size.height > 1,
          bounds.width > 1, bounds.height > 1 else { return }
    longFitApplied = true
    isApplyingLongFit = true
    defer { isApplyingLongFit = false }

    let fitScale = min(bounds.width / image.size.width, bounds.height / image.size.height)
    let contentWidth = max(image.size.width * fitScale, 1)
    let neededZoom = bounds.width / contentWidth
    guard neededZoom > 1.02 else { return }
    scrollView.minimumZoomScale = 1
    scrollView.maximumZoomScale = min(max(5, neededZoom), Self.longImageMaximumZoom)
    scrollView.setZoomScale(neededZoom, animated: false)
    scrollView.contentOffset = CGPoint(x: 0, y: 0)
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    // 旋转 / 分屏改宽后容器尺寸变了：框架把缩放回位到 fit，长图要按新宽重做 fit-width，
    // 否则会退回长边铺满（1024pt 宽的页面上长图缩成一条）。
    if bounds.size != longFitBoundsSize {
      longFitBoundsSize = bounds.size
      longFitApplied = false
    }
    startGIFIfReady()
    if wantsLongFit && !longFitApplied {
      applyLongImageFitIfNeeded()
    }
  }

  // MARK: 手势回调（覆写框架行为，保持旧查看器交互）

  /// 单击 = 显隐 chrome（旧查看器 toggleUI）；框架默认是关闭浏览器，
  /// 这里按"保持现有交互"覆写。如需回到框架默认（iOS Photos 单击关闭），
  /// 删掉本覆写即可。
  override func handleSingleTap(_ gesture: UITapGestureRecognizer) {
    onSingleTap?()
  }

  /// 长图阅读模式（fit-width）允许"缩放态 + 贴顶下拉"退出：那一页整图就是"读"，贴顶下拉除了退出
  /// 没有别的含义。框架守卫默认对缩放态一律拒绝（JXPhotoBrowserViewController 的 isZoomed 分支），
  /// 于是长图只能点关闭按钮退出（文件头缺口 4）。普通图恒 false（继承默认）：缩放态拖拽应当平移已放大的图。
  /// 取的是**配置意图** wantsLongFit（configure 时按长宽比算出的），不是"是否已应用 fit"，首帧守卫即正确。
  /// ⚠️ 必须在 Cell 上覆写：框架读的是 photoCell（JXZoomImageCell），不是 VC。
  override var allowsDismissWhileZoomed: Bool { self.wantsLongFit }

  override func photoBrowserDismissInteractionDidChange(isInteracting: Bool) {
    super.photoBrowserDismissInteractionDidChange(isInteracting: isInteracting)
    onDismissInteractionChange?(isInteracting)
  }
}

// MARK: - 长按菜单（UIContextMenuInteraction + UIMenu，同 TiebaPhotoContextMenuView）

extension TiebaPhotoBrowserImageCell: UIContextMenuInteractionDelegate {
  func contextMenuInteraction(
    _ interaction: UIContextMenuInteraction,
    configurationForMenuAtLocation location: CGPoint
  ) -> UIContextMenuConfiguration? {
    UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { [weak self] _ in
      self?.imageMenu()
    }
  }

  /// 无预览：页面本身已是大图（同 TiebaPhotoContextMenuView previewEnabled=false
  /// 的分支）；返回 nil 让系统把菜单直接弹在长按位置。
  /// ⚠️ iOS 16 起旧名 previewForHighlightingMenuWithConfiguration 已废弃并
  /// 换成 configuration:highlightPreview… 形态（UIContextMenuInteraction.h:123/
  /// 132/167/179）：只实现旧名会静默不生效（连带 TiebaPhotoContextMenuView.swift
  /// :112-118 的同名旧实现同样没被系统调用，属既有隐患）。
  func contextMenuInteraction(
    _ interaction: UIContextMenuInteraction,
    configuration: UIContextMenuConfiguration,
    highlightPreviewForItemWithIdentifier identifier: any NSCopying
  ) -> UITargetedPreview? {
    nil
  }

  func contextMenuInteraction(
    _ interaction: UIContextMenuInteraction,
    configuration: UIContextMenuConfiguration,
    dismissalPreviewForItemWithIdentifier identifier: any NSCopying
  ) -> UITargetedPreview? {
    nil
  }
}
