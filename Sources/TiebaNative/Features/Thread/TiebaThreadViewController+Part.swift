// TiebaThreadViewController 的第二片（由 TiebaThreadViewController.swift 拆出，逐字搬运；成员跨文件可见性只在确实被引用的那一处放宽）。

import UIKit

extension TiebaThreadViewController {
  func forumBarItems() -> [UIBarButtonItem]? {
    // 数据没落地时用快照（点卡片进帖必写）：否则首包前右侧是空的，首包一到吧按钮
    // 才"突然"出现（用户实证）。深链无快照时仍等首包。
    let forumName = thread?.forumName ?? knownSnapshot?.forumName ?? ""
    guard !forumName.isEmpty else { return nil }
    let label = "进入\(forumName)吧"
    let avatar = thread?.forumAvatar ?? knownSnapshot?.forumAvatarURL?.absoluteString ?? ""
    // 缓存命中即复用（签名 = 吧名|头像|是否显示吧名）：加载更多回复时 apply 会再调
    // syncNativeScreenChrome，若重建 customView，头像会重新异步加载而闪一下。
    let showsForumNameForCache = TiebaPreferenceSnapshot.bool("threadShowForumName", default: true)
    // 主题也进签名：深浅色切换要换 navTint / 头像占位底色，不能复用旧 item。
    let signature = "\(forumName)|\(avatar)|\(showsForumNameForCache)|\(TiebaChromeTheme.current.dark)"
    if let cachedForumBarSignature, cachedForumBarSignature == signature,
       let cachedForumBarItems {
      return cachedForumBarItems
    }
    func remember(_ items: [UIBarButtonItem]) -> [UIBarButtonItem] {
      cachedForumBarSignature = signature
      cachedForumBarItems = items
      return items
    }
    let item = TiebaThreadForumAvatarItem(frame: CGRect(x: 0, y: 0, width: 30, height: 30))
    item.setForumName(showsForumNameForCache ? forumName : "")
    item.accessibilityLabel = label
    item.accessibilityHint = "打开吧主页"
    if !avatar.isEmpty, let url = URL(string: avatar) {
      item.button.load(url: url)
    } else {
      item.button.showPlaceholder()
    }
    item.addAction(UIAction { [weak self, weak item] _ in
      guard let self, let item else { return }
      self.openForum(from: item)
    }, for: .touchUpInside)
    return remember([UIBarButtonItem(customView: item)])
  }

  private func openForum(from item: UIView) {
    let name = thread?.forumName ?? knownSnapshot?.forumName ?? ""
    guard !name.isEmpty else { return }
    TiebaSceneHaptics.fire("press")
    // 导航栏在 push/pop 期间会卸载或替换 customView。把点击位置保存在帖子自己的视图里。
    let anchor = forumZoomAnchor
    anchor.isUserInteractionEnabled = false
    anchor.isAccessibilityElement = false
    if anchor.superview == nil { view.addSubview(anchor) }
    anchor.frame = item.convert(item.bounds, to: view)
    anchor.autoresizingMask = [.flexibleLeftMargin, .flexibleBottomMargin]
    TiebaNavigator.shared.navigate(.forum(name: name, forumId: thread?.forumId ?? "")) { [weak anchor] in anchor }
  }

  // MARK: - 浏览记录 / 收藏图片快照（原生 KV / SQLite，与 JS 同一份存储）

  func recordVisitIfNeeded() {
    guard !recordedVisit, let thread, !thread.id.isEmpty else { return }
    guard !TiebaPreferenceSnapshot.bool("incognitoMode", default: false) else { return }
    recordedVisit = true
    let now = Int(Date().timeIntervalSince1970 * 1000)
    let values: [[String: Any]] = [
      ["v": "thread"], ["v": thread.id], ["v": thread.forumId],
      ["v": thread.forumName], ["v": ""], ["v": thread.title],
      ["v": thread.authorName], ["v": thread.authorPortrait], ["v": now],
    ]
    Task.detached(priority: .utility) {
      let database = TiebaSQLite.mainDatabase
      _ = try? TiebaSQLite.shared.run(
        database: database,
        sql: "DELETE FROM visit_history WHERE type = ? AND thread_id = ?",
        params: [["v": "thread"], ["v": thread.id]]
      )
      _ = try? TiebaSQLite.shared.run(
        database: database,
        sql: """
          INSERT INTO visit_history (
            type, thread_id, forum_id, forum_name, avatar, title, author_name, author_portrait, timestamp
          ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
          """,
        params: values
      )
      _ = try? TiebaSQLite.shared.run(
        database: database,
        sql: """
          DELETE FROM visit_history WHERE id NOT IN (
            SELECT id FROM visit_history ORDER BY timestamp DESC, id DESC LIMIT ?
          )
          """,
        params: [["v": 200]]
      )
    }
  }

  private static let favoriteImagesKey = "@tiebalite:favorite_images_v1"

  func saveFavoriteImages(threadId: String) {
    let images = (mainPost?.images ?? [])
      .map { $0.src.isEmpty ? $0.originSrc : $0.src }
      .filter { !$0.isEmpty }
      .prefix(6)
    guard !images.isEmpty else { return }
    var map = favoriteImagesMap()
    map[threadId] = Array(images)
    if map.count > 200 {
      for key in map.keys.prefix(map.count - 200) { map.removeValue(forKey: key) }
    }
    guard let data = try? JSONSerialization.data(withJSONObject: map),
          let text = String(data: data, encoding: .utf8) else { return }
    try? TiebaKvStore.shared.set(key: Self.favoriteImagesKey, value: text)
  }

  func removeFavoriteImages(threadId: String) {
    var map = favoriteImagesMap()
    guard map[threadId] != nil else { return }
    map.removeValue(forKey: threadId)
    guard let data = try? JSONSerialization.data(withJSONObject: map),
          let text = String(data: data, encoding: .utf8) else { return }
    try? TiebaKvStore.shared.set(key: Self.favoriteImagesKey, value: text)
  }

  private func favoriteImagesMap() -> [String: [String]] {
    guard let raw = TiebaKvStore.shared.get(key: Self.favoriteImagesKey),
          let data = raw.data(using: .utf8),
          let object = try? JSONSerialization.jsonObject(with: data) as? [String: [String]]
    else { return [:] }
    return object
  }
}

// MARK: - 顶栏吧头像（方形外壳：customView 被系统按条形拉伸时头像也不会变胶囊）

/// TiebaBarAvatarButton 的圆角按 init 尺寸（30/2）一次算好，栏内 customView 在
/// iOS 26 会被拉伸（宽 > 高）→ 圆角 15 < 宽/2 即药丸。外壳自己可被拉伸，但把按钮
/// 恒钉在 30×30 正方里，头像永远是正圆。
private final class TiebaThreadForumAvatarItem: UIControl {
  private static let avatarSide: CGFloat = 30
  private static let spacing: CGFloat = 6
  /// 胶囊内左右内边距：文字/头像不贴着胶囊边缘（需求：别完全贴着）。
  private static let horizontalPadding: CGFloat = 6
  /// 吧名最大宽度：再长就省略（导航栏右侧两侧都要留出返回按钮的空间）。
  private static let maxNameWidth: CGFloat = 92

  let button = TiebaBarAvatarButton(frame: CGRect(x: 0, y: 0, width: 30, height: 30))
  private let nameLabel = UILabel()
  private var contentWidth = TiebaThreadForumAvatarItem.avatarSide

  override init(frame: CGRect) {
    super.init(frame: frame)
    isAccessibilityElement = true
    accessibilityTraits = .button
    button.isUserInteractionEnabled = false
    button.isAccessibilityElement = false
    addSubview(button)
    nameLabel.font = TiebaFont.with(size: 13, weight: .semibold)
    nameLabel.textColor = TiebaChromeTheme.current.navTint
    nameLabel.lineBreakMode = .byTruncatingTail
    nameLabel.textAlignment = .left
    nameLabel.isUserInteractionEnabled = false
    // 整块 customView 都由按钮 + 文字组成，文字也跟随按钮点击（点在哪都进吧）。
    addSubview(nameLabel)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

  /// issue #8：头像旁显示吧名（如「iphone吧」→ 已有「吧」后缀时不再重复拼）。
  func setForumName(_ name: String) {
    let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else {
      nameLabel.text = nil
      contentWidth = Self.avatarSide
      invalidateIntrinsicContentSize()
      setNeedsLayout()
      return
    }
    nameLabel.text = trimmed.hasSuffix("吧") ? trimmed : trimmed + "吧"
    let textWidth = ceil(
      (nameLabel.text! as NSString).size(
        withAttributes: [.font: nameLabel.font as Any]
      ).width)
    contentWidth =
      Self.horizontalPadding * 2 + Self.avatarSide + Self.spacing
      + min(textWidth, Self.maxNameWidth)
    invalidateIntrinsicContentSize()
    setNeedsLayout()
  }

  override var intrinsicContentSize: CGSize { CGSize(width: contentWidth, height: Self.avatarSide) }

  override func layoutSubviews() {
    super.layoutSubviews()
    let side = Self.avatarSide
    let pad = Self.horizontalPadding
    // 只有头像时保持旧的紧凑尺寸（胶囊贴着头像），带吧名时左右各留 pad。
    let hasName = nameLabel.text?.isEmpty == false
    let left = hasName ? pad : 0
    let right = hasName ? pad : 0
    // 头像钉在最右、文字在左：导航栏右侧 item 的视觉重心与系统返回按钮对称。
    button.frame = CGRect(
      x: bounds.width - right - side, y: (bounds.height - side) / 2, width: side, height: side)
    nameLabel.frame = CGRect(
      x: left,
      y: 0,
      width: max(0, bounds.width - right - side - Self.spacing - left),
      height: bounds.height
    )
  }
}

// MARK: - 帖内浮动快捷栏

final class TiebaThreadFloatingBar: UIView {
  enum Action {
    case reply
    case agree
    case collect
    case back
  }

  var onAction: ((Action) -> Void)?
  var moreMenu: UIMenu? {
    get { moreButton.menu }
    set { moreButton.menu = newValue }
  }

  /// 浮动栏是 chrome：底层用系统液态玻璃，上面只铺一层很薄的卡片色 tint 保证文字
  /// 可读；阴影画在容器层，layoutSubviews 里固定 shadowPath。材质只在 init 建一次，
  /// 滚动路径绝不新建 UIVisualEffectView / mask / shadow。
  private let glass = TiebaGlassContainerView.makeEffect(clear: true)
  private let background = UIView()
  private let replyButton = TiebaThreadFloatingBar.makeButton("square.and.pencil")
  // 横栏的计数在心形上方，竖栏的计数在心形下方。
  private let agreeButton = TiebaThreadFloatingBar.makeButton(nil)
  private let agreeIcon = UIImageView()
  private let agreeCount = UILabel()
  private let collectButton = TiebaThreadFloatingBar.makeButton("star")
  private let moreButton = TiebaThreadFloatingBar.makeButton("ellipsis")
  private let backButton = TiebaThreadFloatingBar.makeButton("chevron.backward")
  private let agreeHighlight = UIView()
  private let collectHighlight = UIView()
  private let buttonStack = UIStackView()
  private var placementConstraints: [NSLayoutConstraint] = []
  private static let visibilityAnimationKey = "tieba.floating.visibility"
  var isVertical: Bool { buttonStack.axis == .vertical }
  private var palette: TiebaFeedRowPalette = .default
  /// 只在真正变化时播选中弹簧；每次数据落地/主题重配不重复起动画。
  private var observedHasAgree: Bool?
  private var observedIsCollected: Bool?
  private var observedZanNum: Int?

  private var barHidden = false
  /// 滚动方向门：累积 ΔY > 14pt 才翻转（上游 ListView.swift:1023-1029），见 TiebaScrollDirectionGate。
  private var scrollDirectionGate = TiebaScrollDirectionGate()

  override init(frame: CGRect) {
    super.init(frame: frame)
    // 不自裁：投影画在本层，圆角由 background 自己裁（子视图都在界内）。
    clipsToBounds = false
    layer.cornerRadius = 27
    layer.cornerCurve = .continuous
    layer.shadowColor = UIColor.black.cgColor
    layer.shadowOpacity = 0.14
    layer.shadowRadius = 18
    layer.shadowOffset = CGSize(width: 0, height: 8)
    glass.isUserInteractionEnabled = false
    glass.clipsToBounds = true
    glass.layer.cornerRadius = 27
    glass.layer.cornerCurve = .continuous
    addSubview(glass)
    background.layer.cornerRadius = 27
    background.layer.cornerCurve = .continuous
    background.clipsToBounds = true
    background.isUserInteractionEnabled = false
    addSubview(background)
    for highlight in [agreeHighlight, collectHighlight] {
      highlight.isUserInteractionEnabled = false
      highlight.isHidden = true
      highlight.layer.cornerCurve = .continuous
      addSubview(highlight)
    }
    buttonStack.axis = .horizontal
    buttonStack.distribution = .fillEqually
    buttonStack.alignment = .fill
    backButton.isHidden = true
    backButton.accessibilityLabel = "返回上一级"
    TiebaChrome.installChromePressHaptics(on: backButton)
    for button in [replyButton, agreeButton, collectButton, moreButton, backButton] {
      buttonStack.addArrangedSubview(button)
    }
    addSubview(buttonStack)
    agreeIcon.contentMode = .scaleAspectFit
    agreeIcon.isUserInteractionEnabled = false
    addSubview(agreeIcon)
    // 帖子详情的点赞数（正文级）：等宽数字保留，字号随正文字号走。
    agreeCount.font = TiebaFont.with(
      size: 11 * TiebaTypography.bodyScale(), weight: .semibold, traits: .monospacedNumbers)
    agreeCount.textAlignment = .center
    agreeCount.adjustsFontSizeToFitWidth = true
    agreeCount.minimumScaleFactor = 0.75
    agreeCount.isUserInteractionEnabled = false
    addSubview(agreeCount)
    replyButton.addTarget(self, action: #selector(handleReply), for: .touchUpInside)
    agreeButton.addTarget(self, action: #selector(handleAgree), for: .touchUpInside)
    collectButton.addTarget(self, action: #selector(handleCollect), for: .touchUpInside)
    backButton.addTarget(self, action: #selector(handleBack), for: .touchUpInside)
    moreButton.showsMenuAsPrimaryAction = true
    for case let button as UIButton in buttonStack.arrangedSubviews {
      button.addTarget(self, action: #selector(handlePressDown(_:)), for: [.touchDown, .touchDragEnter])
      button.addTarget(
        self,
        action: #selector(handlePressUp(_:)),
        for: [.touchUpInside, .touchUpOutside, .touchCancel, .touchDragExit]
      )
    }
  }

  required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

  func position(onRight: Bool) {
    guard let host = superview, placementConstraints.isEmpty || onRight != isVertical else { return }
    NSLayoutConstraint.deactivate(placementConstraints)
    let safe = host.safeAreaLayoutGuide
    buttonStack.axis = onRight ? .vertical : .horizontal
    backButton.isHidden = !onRight
    if onRight {
      // 右侧略低于中线；横屏或较矮的分栏内，优先让五个按钮留在安全区。
      let centerY = centerYAnchor.constraint(equalTo: safe.centerYAnchor, constant: 64)
      centerY.priority = .defaultLow
      let height = heightAnchor.constraint(equalToConstant: 248)
      height.priority = .defaultHigh
      placementConstraints = [
        rightAnchor.constraint(equalTo: safe.rightAnchor, constant: -8),
        widthAnchor.constraint(equalToConstant: 48),
        topAnchor.constraint(greaterThanOrEqualTo: safe.topAnchor, constant: 4),
        bottomAnchor.constraint(lessThanOrEqualTo: safe.bottomAnchor, constant: -4),
        centerY, height,
      ]
    } else {
      let width = widthAnchor.constraint(equalTo: host.widthAnchor, multiplier: 0.72)
      width.priority = .defaultHigh
      placementConstraints = [
        centerXAnchor.constraint(equalTo: host.centerXAnchor),
        bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -2),
        widthAnchor.constraint(lessThanOrEqualToConstant: TiebaLayout.floatingMaxWidth),
        heightAnchor.constraint(equalToConstant: 54), width,
      ]
    }
    NSLayoutConstraint.activate(placementConstraints)
    layer.removeAnimation(forKey: Self.visibilityAnimationKey)
    layer.transform = CATransform3DIdentity
    barHidden = false
    accessibilityElementsHidden = false
    scrollDirectionGate = TiebaScrollDirectionGate()
    setNeedsLayout()
  }

  func configure(hasAgree: Bool, zanNum: Int, isCollected: Bool, palette: TiebaFeedRowPalette) {
    let previousHasAgree = observedHasAgree
    let previousIsCollected = observedIsCollected
    let previousZanNum = observedZanNum
    observedHasAgree = hasAgree
    observedIsCollected = isCollected
    observedZanNum = zanNum
    self.palette = palette
    let darkAppearance = palette.isNight || traitCollection.userInterfaceStyle == .dark
    glass.overrideUserInterfaceStyle = darkAppearance ? .dark : .light
    background.backgroundColor = palette.card.withAlphaComponent(darkAppearance ? 0.26 : 0.14)
    // 浮动玻璃条不再勾深色 hairline；边界交给玻璃材质和 shadow。
    background.layer.borderWidth = 0
    background.layer.borderColor = UIColor.clear.cgColor
    layer.shadowOpacity = darkAppearance ? 0.32 : 0.14
    agreeIcon.image = UIImage(
      systemName: hasAgree ? "heart.fill" : "heart",
      withConfiguration: UIImage.SymbolConfiguration(pointSize: 22, weight: .regular)
    )
    agreeIcon.tintColor = hasAgree ? palette.liked : palette.text
    agreeHighlight.backgroundColor = palette.liked.withAlphaComponent(0.12)
    agreeHighlight.isHidden = hasAgree == false
    collectButton.setImage(UIImage(systemName: isCollected ? "star.fill" : "star"), for: .normal)
    collectButton.tintColor = isCollected ? UIColor.systemYellow : palette.text
    collectHighlight.backgroundColor = UIColor.systemYellow.withAlphaComponent(0.14)
    collectHighlight.isHidden = isCollected == false
    replyButton.tintColor = palette.text
    backButton.tintColor = palette.text
    moreButton.tintColor = palette.text
    agreeCount.text = zanNum > 0 ? TiebaForumFormat.count(zanNum) : ""
    agreeCount.textColor = TiebaAccessibleColors.metadata
    // 点赞与收藏的读屏名称、选中状态和计数随数据更新。
    replyButton.accessibilityLabel = "回复主贴"
    agreeButton.accessibilityLabel = hasAgree ? "取消点赞" : "点赞"
    agreeButton.accessibilityTraits = hasAgree ? [.button, .selected] : .button
    agreeButton.accessibilityValue = zanNum > 0 ? "\(zanNum)" : nil
    collectButton.accessibilityLabel = isCollected ? "取消收藏" : "收藏"
    collectButton.accessibilityTraits = isCollected ? [.button, .selected] : .button
    collectButton.accessibilityValue = isCollected ? "已收藏" : nil
    moreButton.accessibilityLabel = "更多操作"
    if window != nil, let previousHasAgree {
      if previousHasAgree != hasAgree {
        TiebaInteractiveMotion.pulse(agreeIcon, from: 0.82)
        TiebaInteractiveMotion.pulse(agreeCount, from: 0.92)
      } else if let previousZanNum, previousZanNum != zanNum {
        TiebaInteractiveMotion.pulse(agreeCount, from: 0.92)
      }
    }
    if window != nil, let previousIsCollected, previousIsCollected != isCollected {
      if let star = collectButton.imageView {
        TiebaInteractiveMotion.pulse(star, from: 0.84)
      } else {
        TiebaInteractiveMotion.pulse(collectButton, from: 0.84)
      }
    }
    setNeedsLayout()
  }

  /// 滚动自动隐藏（原 useFloatingBarAutoHide 的上下阈值 ±0.3）。
  ///
  /// ⚠️ 方向按**手指**判，而 pan 手势的 velocity 与 contentOffset 增量符号相反：
  /// 手指上滑（翻看后面的楼）⇒ velocity.y < 0，此时收起；手指下滑（往回翻）⇒
  /// velocity.y > 0，此时露出。旧 JS 判的是 contentOffset 增量（上滑为正），
  /// 原生照抄阈值时用了 pan 速度却没翻符号，方向正好是反的（2026-09-17 修）。
  ///
  /// [按上游改判据] 改前是**瞬时 pan 速度 ±0.3pt/s** —— 0.3pt/s 等于"凡动必判"，
  /// 手指抖一下浮条就翻一次（0.3 这个数只起了"非零"的作用）。
  /// 改后走上游的**累积位移**判据：带符号 ΔY 累加，越过 14.0pt 才翻方向
  ///（submodules/Display/Source/ListView.swift:1023-1029，见 TiebaScrollDirectionGate）。
  /// 手感变化：显隐**更稳、更可预期** —— 轻轻抖不再切换；真的要往下看/往回翻时才收放，
  /// 且同方向连读滚动只翻转一次（累加清零），不再每帧重判。
  func handleScroll(_ scrollView: UIScrollView) {
    // 列表顶点的 contentOffset 是负的顶部内缩。统一成从正文顶点算起的阅读距离。
    let distanceFromTop = scrollView.contentOffset.y + scrollView.adjustedContentInset.top
    let isAtTop = distanceFromTop <= 1
    if isAtTop {
      if barHidden { setBarHidden(false) }
      // 下拉回弹都以页首为起点，下一帧即可计入手势位移。
      scrollDirectionGate = TiebaScrollDirectionGate(contentOffsetY: 0)
      return
    }
    // 首屏布局和自动定位楼层也会发滚动回调；竖栏只跟随手势及其惯性。
    if isVertical && !scrollView.isDragging && !scrollView.isDecelerating {
      scrollDirectionGate.reset()
      return
    }
    guard let direction = scrollDirectionGate.update(contentOffsetY: distanceFromTop) else { return }
    switch direction {
    case .forward:
      if !barHidden { setBarHidden(true) }
    case .backward:
      if barHidden { setBarHidden(false) }
    }
  }

  private func setBarHidden(_ value: Bool) {
    guard value != barHidden else { return }
    barHidden = value
    accessibilityElementsHidden = value
    // 显隐只由 TiebaScrollDirectionGate 的方向翻转触发；同一方向连续滚动不会重复
    // 进入这里。动画本身可中断：新方向到来时从 presentation 当前位置接新弹簧。
    TiebaInteractiveMotion.springTransform(
      self,
      to: value ? hiddenTransform : CATransform3DIdentity,
      key: Self.visibilityAnimationKey
    )
  }

  private var hiddenTransform: CATransform3D {
    guard isVertical, let host = superview else { return CATransform3DMakeTranslation(0, 120, 0) }
    // 位移到宿主的物理右边界之外，包含横屏安全区和玻璃投影。
    let distance = host.bounds.maxX - center.x + bounds.width / 2 + layer.shadowRadius * 2
    return CATransform3DMakeTranslation(distance, 0, 0)
  }

  func updateHiddenPosition() {
    guard barHidden, isVertical, !CATransform3DEqualToTransform(layer.transform, hiddenTransform) else { return }
    layer.removeAnimation(forKey: Self.visibilityAnimationKey)
    layer.transform = hiddenTransform
  }

  /// 底栏在页面出现时短暂浮入。竖栏直接显示在最终位置。
  func playEntranceIfNeeded() {
    guard !isVertical, window != nil, isHidden == false, barHidden == false else { return }
    let start = CATransform3DConcat(
      CATransform3DMakeScale(0.98, 0.98, 1),
      CATransform3DMakeTranslation(0, 10, 0)
    )
    TiebaInteractiveMotion.springTransform(
      self,
      to: CATransform3DIdentity,
      key: Self.visibilityAnimationKey,
      from: start
    )
  }

  /// 浮条边缘的空白允许列表接收触摸。
  override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
    let hit = super.hitTest(point, with: event)
    if hit === self || hit === buttonStack || hit === background || hit === glass {
      return nil
    }
    return hit
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    layer.cornerRadius = min(bounds.width, bounds.height) / 2
    glass.frame = bounds
    glass.layer.cornerRadius = layer.cornerRadius
    background.frame = bounds
    background.layer.cornerRadius = layer.cornerRadius
    // 投影轮廓按实际尺寸给（没有它 Core Animation 每帧从图层内容算轮廓）。
    layer.shadowPath = UIBezierPath(
      roundedRect: bounds,
      cornerRadius: layer.cornerRadius
    ).cgPath
    // 先让 stack 落位：下面 layoutAgreeContent 读的是 agreeButton.frame（箭头/计数）。
    // 横栏保持原有的 44pt 点击高度，竖栏让五个按钮均分高度。
    buttonStack.frame = isVertical
      ? bounds.insetBy(dx: 0, dy: 4)
      : CGRect(x: 0, y: bounds.midY - 22, width: bounds.width, height: 44)
    buttonStack.layoutIfNeeded()
    layoutSelectionHighlights()
    layoutAgreeContent()
  }

  private func layoutSelectionHighlights() {
    let side: CGFloat = 36
    let pairs: [(UIView, UIButton)] = [
      (agreeHighlight, agreeButton),
      (collectHighlight, collectButton),
    ]
    for (highlight, button) in pairs {
      let center = buttonStack.convert(button.center, to: self)
      highlight.frame = CGRect(
        x: center.x - side / 2,
        y: center.y - side / 2,
        width: side,
        height: side
      )
      highlight.layer.cornerRadius = side / 2
    }
  }

  /// 横栏心形与其他按钮对齐；竖栏把心形与下方计数一起居中。
  private func layoutAgreeContent() {
    let iconSize = isVertical ? (agreeIcon.image?.size ?? .zero) : CGSize(width: 20, height: 20)
    let hasCount = !(agreeCount.text ?? "").isEmpty
    let center = buttonStack.convert(agreeButton.center, to: self)
    let countHeight = ceil(agreeCount.font.lineHeight)
    let iconY = center.y - iconSize.height / 2 - (isVertical && hasCount ? (countHeight + 2) / 2 : 0)
    agreeIcon.frame = CGRect(
      x: center.x - iconSize.width / 2,
      y: iconY,
      width: iconSize.width,
      height: iconSize.height
    )
    agreeCount.isHidden = !hasCount
    if hasCount {
      agreeCount.sizeToFit()
      let width = min(ceil(agreeCount.bounds.width) + 2, agreeButton.bounds.width)
      agreeCount.frame = CGRect(
        x: center.x - width / 2,
        y: isVertical ? agreeIcon.frame.maxY + 2 : agreeIcon.frame.minY - 2 - countHeight,
        width: width,
        height: countHeight
      )
    }
  }

  @objc private func handlePressDown(_ sender: UIButton) {
    TiebaInteractiveMotion.press(sender, pressed: true)
  }

  @objc private func handlePressUp(_ sender: UIButton) {
    TiebaInteractiveMotion.press(sender, pressed: false)
  }

  @objc private func handleReply() { onAction?(.reply) }
  @objc private func handleAgree() { onAction?(.agree) }
  @objc private func handleCollect() { onAction?(.collect) }
  @objc private func handleBack() { onAction?(.back) }

  private static func makeButton(_ symbol: String?) -> UIButton {
    let button = UIButton(type: .system)
    if let symbol {
      button.setImage(
        UIImage(
          systemName: symbol,
          withConfiguration: UIImage.SymbolConfiguration(pointSize: 20, weight: .regular)
        ),
        for: .normal
      )
    }
    return button
  }
}

