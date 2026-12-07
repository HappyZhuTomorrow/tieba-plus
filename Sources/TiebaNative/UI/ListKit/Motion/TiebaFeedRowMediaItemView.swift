// 从 TiebaFeedRowMotionViews.swift 拆出（按类型分文件，纯搬运、整类型逐字搬走）。

import UIKit
import Nuke
import NukeExtensions

// MARK: - 媒体单元（单图 / 图片带一格 / 视频 poster 共用）

// 访问级 private → internal（H10 拆分，Lead 裁决 B）：final 被留在 TiebaFeedRowView.swift 的主类 TiebaFeedRowView 引用，
// 拆分后跨文件 private 不可见；只放宽这一处，其余成员访问级不动。
final class TiebaFeedRowMediaItemView: UIView {
  private let imageView = TiebaGIFImageView()
  private var gifCandidates: [URL?] = []
  private var gifProbe: Task<Void, Never>?
  private var gifURL: URL?
  private var gifLoadStarted = false

  /// 进帖转场的图片配对用（同模块内部）：媒体项不持有 threadId，由行视图下发 id。
  var heroImageView: UIView { imageView }
  private var requestedURL: URL?
  private let longBadge = TiebaFeedRowBadgeView(text: "长图", systemImage: "arrow.down")
  private let gifBadge = TiebaFeedRowBadgeView(text: "GIF", systemImage: nil, backgroundless: true)

  private let moreOverlay = UIView()
  private let moreLabel = UILabel()
  /// 视频播放入口：单张 play.circle.fill（此前是手拼的 44pt 圆底 + 独立 play 图标，
  /// 图标字号与容器不齐）。
  private let playBadge = UIImageView()

  /// 行下发的主题色板（占位底色）。
  var palette: TiebaFeedRowPalette = .default {
    didSet { backgroundColor = palette.placeholder }
  }

  /// 长按菜单上下文（行下发）：媒体序号、是否启用、动作回调。
  var mediaIndex = 0
  var badgeBottomInset: CGFloat = 8
  var contextMenuEnabled = false
  var onMenuAction: ((Int, String) -> Void)?
  /// 长按预览提交（点预览进大图）：媒体序号向行视图冒泡，由列表侧按格现算
  /// 几何并复用点图入口；本视图不构造任何几何、不开查看器。
  var onPreviewCommit: ((Int) -> Void)?
  /// 预览加载目标 = 压缩显示档（产品要求：长按菜单预览仍显示压缩图）；
  /// 保存/分享用原图不经这里——动作 payload 由行模型单独取 originURL。
  private var fullURL: URL?
  private var pixelWidth: Double = 0
  private var pixelHeight: Double = 0
  private var contextMenuInteraction: UIContextMenuInteraction?

  override init(frame: CGRect) {
    super.init(frame: frame)
    // 不再 clipsToBounds：静态图的圆角由管线烘焙进位图（displayProcessor/
    // fitDisplayProcessor，位图与显示框逐像素等价），裁切挂在每帧离屏合成上
    // （仓内 TiebaPostRowView 同结论）。GIF 档例外：tiebaLoadGifImage 里临时
    // 开回 clipsToBounds（帧不烘焙圆角）。cornerRadius 仍保留——它裁的是本层
    // 占位底色（纯色随圆角自动剪裁，不需要 masksToBounds）。
    clipsToBounds = false
    backgroundColor = palette.placeholder
    imageView.contentMode = .scaleAspectFill
    addSubview(imageView)
    addSubview(longBadge)
    addSubview(gifBadge)

    moreOverlay.backgroundColor = UIColor.black.withAlphaComponent(0.5)
    moreOverlay.isHidden = true
    moreLabel.font = .systemFont(ofSize: 24, weight: .bold)
    moreLabel.textColor = .white
    moreLabel.textAlignment = .center
    moreOverlay.addSubview(moreLabel)
    addSubview(moreOverlay)

    playBadge.image = UIImage(
      systemName: "play.circle.fill",
      withConfiguration: UIImage.SymbolConfiguration(pointSize: 40, weight: .regular)
    )
    playBadge.tintColor = .white
    playBadge.contentMode = .scaleAspectFit
    playBadge.isHidden = true
    addSubview(playBadge)
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) is not supported")
  }

  func prepareForReuse() {
    TiebaHeroTransition.clear(imageView)
    cancelRequest(for: imageView)
    resetGIF()
    imageView.image = nil
    longBadge.isHidden = true
    moreOverlay.isHidden = true
    playBadge.isHidden = true
    moreLabel.text = nil
    contextMenuEnabled = false
    syncContextMenuInteraction()
    requestedURL = nil
    fullURL = nil
    gifCandidates = []
    pixelWidth = 0
    pixelHeight = 0
  }

  /// 转场源图 = 自身 imageView 里那张已加载的图（无图返回 nil）。
  func loadedImage(for url: URL?) -> UIImage? {
    guard let url, requestedURL == TiebaNuke.secureURL(url) else { return nil }
    return imageView.image
  }

  /// 长按菜单开关：只在启用时挂 UIContextMenuInteraction（关闭态零手势开销）。
  private func syncContextMenuInteraction() {
    if contextMenuEnabled {
      if contextMenuInteraction == nil {
        let interaction = UIContextMenuInteraction(delegate: self)
        addInteraction(interaction)
        contextMenuInteraction = interaction
      }
    } else if let interaction = contextMenuInteraction {
      removeInteraction(interaction)
      contextMenuInteraction = nil
    }
  }

  func configure(
    media: TiebaFeedRowMedia?,
    isVideoPoster: Bool,
    remainingCount: Int,
    cornerRadius: CGFloat,
    contentMode: UIView.ContentMode,
    imageContextMenu: Bool,
    contextMenuIndex: Int,
    onMenuAction: ((Int, String) -> Void)?,
    onPreviewCommit: ((Int) -> Void)?
  ) {
    layer.cornerRadius = cornerRadius
    layer.cornerCurve = .continuous
    imageView.layer.cornerRadius = cornerRadius
    imageView.layer.cornerCurve = .continuous
    imageView.contentMode = contentMode
    backgroundColor = palette.placeholder

    mediaIndex = contextMenuIndex
    self.onMenuAction = onMenuAction
    self.onPreviewCommit = onPreviewCommit
    // 视频 poster 不进图片菜单（RN 的 MediaPager 同样只在图片上挂 contextMenu）。
    contextMenuEnabled = imageContextMenu && !isVideoPoster && media != nil
    fullURL = media?.url ?? media?.originURL
    pixelWidth = media?.width ?? 0
    pixelHeight = media?.height ?? 0
    syncContextMenuInteraction()

    longBadge.isHidden = media?.isLong != true
    if !longBadge.isHidden { longBadge.sizeToFit() }
    let candidates: [URL?] = isVideoPoster ? [] : [media?.animatedURL, media?.originURL, media?.url]
    if candidates != gifCandidates {
      resetGIF()
      gifCandidates = candidates
    }
    gifBadge.isHidden = gifURL == nil

    if remainingCount > 0 {
      moreOverlay.isHidden = false
      moreLabel.text = "+\(remainingCount)"
    } else {
      moreOverlay.isHidden = true
      moreLabel.text = nil
    }

    playBadge.isHidden = !isVideoPoster
  }

  private func resetGIF() {
    gifProbe?.cancel()
    gifProbe = nil
    gifURL = nil
    stopGIFLoad()
    imageView.clipsToBounds = false
    gifBadge.isHidden = true
  }

  func load(_ request: ImageRequest?) {
    resetGIF()
    requestedURL = request?.url
    loadImage(with: request, options: TiebaNuke.options(processor: nil), into: imageView)
    guard requestedURL != nil, !gifCandidates.isEmpty else { return }
    gifProbe = Task { [weak self, gifCandidates] in
      guard let url = await TiebaNuke.firstGIFURL(among: gifCandidates),
            !Task.isCancelled, let self else { return }
      self.gifURL = url
      self.gifBadge.isHidden = false
      self.gifBadge.sizeToFit()
      self.startGIFIfReady()
      self.setNeedsLayout()
    }
  }

  private func startGIFIfReady() {
    guard let gifURL, !gifLoadStarted, window != nil, bounds.width > 1, bounds.height > 1 else { return }
    gifLoadStarted = true
    let target = CGSize(width: min(bounds.width, pixelWidth > 0 ? pixelWidth : bounds.width),
                        height: min(bounds.height, pixelHeight > 0 ? pixelHeight : bounds.height))
    tiebaLoadGifImage(gifURL, targetSize: target, contentMode: imageView.contentMode,
                      frameBufferSize: 8, into: imageView,
                      isStale: { [weak self] in self?.gifURL != gifURL })
  }

  private func stopGIFLoad() {
    guard gifLoadStarted else { return }
    tiebaCancelGifLoad(imageView)
    imageView.gifPlayer.recycle()
    gifLoadStarted = false
  }

  override func didMoveToWindow() {
    super.didMoveToWindow()
    if window == nil {
      stopGIFLoad()
    } else {
      startGIFIfReady()
    }
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    imageView.frame = bounds
    startGIFIfReady()
    moreOverlay.frame = bounds
    moreLabel.frame = moreOverlay.bounds
    playBadge.frame = CGRect(
      x: bounds.midX - 22,
      y: bounds.midY - 22,
      width: 44,
      height: 44
    )
    // 长图/GIF 角标：右下角，两个同时存在时水平排开（RN 版固定同位会重叠）。
    var right = bounds.maxX - 8
    if !gifBadge.isHidden {
      gifBadge.frame = CGRect(
        x: right - gifBadge.bounds.width,
        y: bounds.maxY - badgeBottomInset - gifBadge.bounds.height,
        width: gifBadge.bounds.width,
        height: gifBadge.bounds.height
      )
      right -= gifBadge.bounds.width + 4
    }
    if !longBadge.isHidden {
      longBadge.frame = CGRect(
        x: right - longBadge.bounds.width,
        y: bounds.maxY - badgeBottomInset - longBadge.bounds.height,
        width: longBadge.bounds.width,
        height: longBadge.bounds.height
      )
    }
  }
}

// MARK: - 图片长按菜单（对齐 PostImageContextMenu：X 同款系统上下文菜单）

/// 长按媒体格 → 系统上下文菜单（深色压暗 + 大图预览 + 菜单在预览下方）。
/// 菜单项与 RN 的 POST_IMAGE_ACTIONS 逐字对齐（保存照片 / 分享照片）；动作
/// 不在此执行——回传 JS 复用 PostImageContextMenu 的 savePhoto/sharePhoto
/// （水印偏好在动作触发时现读，原生读不到 preferencesStore）。
extension TiebaFeedRowMediaItemView: UIContextMenuInteractionDelegate {
  func contextMenuInteraction(
    _ interaction: UIContextMenuInteraction,
    configurationForMenuAtLocation location: CGPoint
  ) -> UIContextMenuConfiguration? {
    // [采用] 惯性滚动中长按一律不成立 —— 与 TiebaPostRowView 同一守卫（审计 15 号指出此处漏加）。
    // 本视图是 feed 行**唯一的长按入口**，菜单动作带 mediaIndex（见下方），
    // 列表在减速中复用 cell 后会把它落到错的图上，比落错楼层更隐蔽。
    if let host = interaction.view,
       !TiebaDecelerationGuard.shouldAllowLongPress(at: location, in: host) {
      return nil
    }
    guard contextMenuEnabled, imageView.image != nil || fullURL != nil, bounds.width > 0 else {
      return nil
    }
    // 预览首帧 = 屏上已渲染缩略图（零下载），原图后台加载淡入（预览控制器内完成）。
    let snapshot = UIGraphicsImageRenderer(bounds: bounds).image { _ in
      drawHierarchy(in: bounds, afterScreenUpdates: false)
    }
    let previewProvider: UIContextMenuContentPreviewProvider = { [weak self] in
      guard let self else { return nil }
      return TiebaPhotoPreviewViewController(
        initialImage: snapshot,
        fullUrl: self.fullURL?.absoluteString,
        pixelWidth: self.pixelWidth,
        pixelHeight: self.pixelHeight
      )
    }
    let actionProvider: UIContextMenuActionProvider = { [weak self] _ in
      guard let self else { return nil }
      let save = UIAction(
        title: "保存照片",
        image: UIImage(systemName: "square.and.arrow.down")
      ) { [weak self] _ in
        guard let self else { return }
        self.onMenuAction?(self.mediaIndex, "save-image")
      }
      let share = UIAction(
        title: "分享照片",
        image: UIImage(systemName: "square.and.arrow.up")
      ) { [weak self] _ in
        guard let self else { return }
        self.onMenuAction?(self.mediaIndex, "share-image")
      }
      return UIMenu(children: [save, share])
    }
    return UIContextMenuConfiguration(
      identifier: nil,
      previewProvider: previewProvider,
      actionProvider: actionProvider
    )
  }

  /// 升起动画以缩略图格为锚点；格已离开窗口（复用/滚出）时返回 nil——
  /// 飞回目标已死，沿用 TiebaPhotoContextMenuView 的既有防御（真机实证留白）。
  /// ⚠️ 方法名一个字都不能简写/错位：写成 `previewForHighlighting` 这类"几乎
  /// 匹配"的名字编译器只给 warning、系统永远不会调到，锚点会静默失效。
  /// 两个协议名都给：旧名自 iOS 16 起标废弃，但 UIKitCore 里新旧选择器都还在被
  /// 引用（真机上只实现其中一个都可能不被调），两个入口落到同一份实现。
  private func tiebaHighlightPreview() -> UITargetedPreview? {
    guard tiebaIsOnScreen else { return nil }
    return UITargetedPreview(view: self)
  }

  func contextMenuInteraction(
    _ interaction: UIContextMenuInteraction,
    configuration: UIContextMenuConfiguration,
    highlightPreviewForItemWithIdentifier identifier: any NSCopying
  ) -> UITargetedPreview? {
    tiebaHighlightPreview()
  }

  func contextMenuInteraction(
    _ interaction: UIContextMenuInteraction,
    configuration: UIContextMenuConfiguration,
    dismissalPreviewForItemWithIdentifier identifier: any NSCopying
  ) -> UITargetedPreview? {
    nil
  }

  /// （旧协议名，见上：与 identifier 形态同一份实现。）
  func contextMenuInteraction(
    _ interaction: UIContextMenuInteraction,
    previewForHighlightingMenuWithConfiguration configuration: UIContextMenuConfiguration
  ) -> UITargetedPreview? {
    tiebaHighlightPreview()
  }

  /// 收起动画不飞回（同 TiebaPhotoContextMenuView：iOS 26+ 飞回路径留白风险）。
  func contextMenuInteraction(
    _ interaction: UIContextMenuInteraction,
    previewForDismissingMenuWithConfiguration configuration: UIContextMenuConfiguration
  ) -> UITargetedPreview? {
    nil
  }

  /// 菜单升起瞬间的「弹出大图」触觉（RN playImageLiftHaptic）。
  func contextMenuInteraction(
    _ interaction: UIContextMenuInteraction,
    willDisplayMenuFor configuration: UIContextMenuConfiguration,
    animator: UIContextMenuInteractionAnimating?
  ) {
    TiebaSceneHaptics.playImageLift()
  }

  /// 点长按预览 = 提交：收起动画走完再冒泡「打开查看器」（菜单还在时 present
  /// 会与收起动画时序打架）。保存/分享菜单项仍走 onMenuAction，互不影响。
  func contextMenuInteraction(
    _ interaction: UIContextMenuInteraction,
    willPerformPreviewActionForMenuWith configuration: UIContextMenuConfiguration,
    animator: any UIContextMenuInteractionCommitAnimating
  ) {
    let index = mediaIndex
    animator.addCompletion { [weak self] in
      self?.onPreviewCommit?(index)
    }
  }
}
