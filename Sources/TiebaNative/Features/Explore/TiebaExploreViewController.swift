// 发现 tab 根屏：紧凑 iOS 26 玻璃分段（推荐 | 关注 | 热榜）+ 三个常驻子页。
// 分段指示器跟手、切页淡入 + 轻微位移/弹簧收势；子页滚动只在跨阈值时收缩 chrome。
import UIKit

final class TiebaExploreViewController: UIViewController, TiebaTabReselectable, TiebaNativeScreen {
  private let segmented = TiebaExploreSegmentedControl(titles: ["推荐", "关注", "热榜"])
  private let titleLabel = UILabel()
  /// 宽屏布局切换胶囊（自动双列新版 ↔ 点击单列旧版）；窄屏隐藏且在 UIStackView 中自动零宽折叠。
  private let splitModeButton = UIButton(type: .system)
  private let headerLeftStack = UIStackView()
  private var splitModePointer: TiebaPointerInteraction?
  private var splitModeVisible = false
  private var splitModeEnabled = true
  private var splitModeCompact = false
  private let pager = UIPageViewController(transitionStyle: .scroll, navigationOrientation: .horizontal)
  private var isPaging = false
  private var pendingIndex: Int?
  private let personalized = TiebaExploreFeedViewController(segment: .personalized)
  private let concern = TiebaExploreFeedViewController(segment: .concern)
  private let hot = TiebaHotListViewController()
  private var segments: [UIViewController] { [personalized, concern, hot] }
  var activeScrollView: UIScrollView? {
    switch activeIndex {
    case 0: return personalized.pageScrollView
    case 1: return concern.pageScrollView
    default: return hot.pageScrollView
    }
  }
  private var activeIndex = 0
  private var chromeIsCompact = false
  private var compactHeaderConstraints: [NSLayoutConstraint] = []
  private var accessibilityHeaderConstraints: [NSLayoutConstraint] = []
  private var headerTraitRegistration: UITraitChangeRegistration?
  /// 宽屏左右分栏（TiebaExploreSplitViewController）回调：推荐 / 关注 / 热榜三段统一经此透传。
  var onOpenThread: ((_ threadId: String, _ postId: String?, _ forumName: String?, _ forumId: String?) -> Bool)?
  /// 点击顶栏「双列 / 单列」布局切换按钮时回调给外层分栏容器。
  var onToggleSplitMode: (() -> Void)?

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = TiebaListAppearance.pageBackground
    configureChromeReporting()
    titleLabel.text = "首页"
    titleLabel.font = TiebaSimpleText.font(size: 28, weight: .semibold)
    titleLabel.adjustsFontForContentSizeCategory = true
    titleLabel.numberOfLines = 1
    titleLabel.textColor = TiebaExploreSurface.readablePrimary
    titleLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
    titleLabel.accessibilityTraits = .header
    segmented.addTarget(self, action: #selector(handleSegmentChange), for: .valueChanged)
    segmented.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    configureSplitModeButton()
    headerLeftStack.axis = .horizontal
    headerLeftStack.alignment = .center
    headerLeftStack.spacing = 10
    headerLeftStack.addArrangedSubview(titleLabel)
    headerLeftStack.addArrangedSubview(splitModeButton)
    addChild(pager)
    pager.dataSource = self
    pager.delegate = self
    let container = pager.view!
    for subview in [headerLeftStack, segmented, container] as [UIView] {
      subview.translatesAutoresizingMaskIntoConstraints = false
      view.addSubview(subview)
    }
    let safe = view.safeAreaLayoutGuide
    NSLayoutConstraint.activate([
      headerLeftStack.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 20),
      splitModeButton.heightAnchor.constraint(equalToConstant: 32),
      segmented.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -16),
      container.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      container.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      container.topAnchor.constraint(equalTo: segmented.bottomAnchor, constant: 8),
      container.bottomAnchor.constraint(equalTo: view.bottomAnchor),
    ])
    compactHeaderConstraints = [
      headerLeftStack.centerYAnchor.constraint(equalTo: segmented.centerYAnchor),
      segmented.topAnchor.constraint(equalTo: safe.topAnchor, constant: 2),
      segmented.leadingAnchor.constraint(
        greaterThanOrEqualTo: headerLeftStack.trailingAnchor,
        constant: 8
      ),
    ]
    accessibilityHeaderConstraints = [
      headerLeftStack.topAnchor.constraint(equalTo: safe.topAnchor, constant: 8),
      headerLeftStack.trailingAnchor.constraint(lessThanOrEqualTo: safe.trailingAnchor, constant: -16),
      segmented.topAnchor.constraint(equalTo: headerLeftStack.bottomAnchor, constant: 10),
      segmented.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 16),
    ]
    updateHeaderLayout(animated: false)
    headerTraitRegistration = registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) {
      (controller: TiebaExploreViewController, _: UITraitCollection) in
      controller.updateHeaderLayout(animated: true)
      controller.personalized.contentSizeDidChange()
      controller.concern.contentSizeDidChange()
      controller.hot.contentSizeDidChange()
    }
    pager.didMove(toParent: self)
    pager.setViewControllers([personalized], direction: .forward, animated: false)
    finishPaging()
  }

  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    // 只让当前可见段做零网络的本地回推（不可见段会白发一次）。
    (segments[activeIndex] as? TiebaExploreFeedViewController)?.handleFocus()
    updateChrome(for: activeIndex, animated: false)
    #if DEBUG
    // 无头 UI 冒烟：用 simctl launch 的 env 自动触发一次「底栏重按刷新」，
    // 用于对刷新后的 top anchor 做截图/日志验收。Release 不存在此路径。
    if ProcessInfo.processInfo.environment["TIEBA_UI_AUTO_REFRESH"] == "1" {
      DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
        self?.tabReselected()
      }
    }
    #endif
  }

  /// 底栏重复点击（tab 根屏）：只有当前可见段响应。
  func tabReselected() {
    (segments[activeIndex] as? TiebaTabReselectable)?.tabReselected()
  }

  func screenThemeDidChange() {
    view.backgroundColor = TiebaListAppearance.pageBackground
    applySplitModeButtonStyle()
  }

  /// 由外层 TiebaExploreSplitViewController 同步顶栏「双列 / 单列」切换胶囊的可见性与样式。
  func setSplitTogglePresentation(visible: Bool, splitEnabled: Bool, compact: Bool) {
    splitModeVisible = visible
    splitModeEnabled = splitEnabled
    splitModeCompact = compact
    splitModeButton.isHidden = !visible
    headerLeftStack.spacing = compact ? 6 : 10
    applySplitModeButtonStyle()
  }

  private func configureSplitModeButton() {
    splitModeButton.isHidden = true
    splitModeButton.setContentCompressionResistancePriority(.required, for: .horizontal)
    splitModeButton.setContentHuggingPriority(.required, for: .horizontal)
    splitModeButton.addAction(UIAction { [weak self] _ in
      self?.onToggleSplitMode?()
    }, for: .touchUpInside)
    splitModePointer = TiebaPointerInteraction(view: splitModeButton)
    applySplitModeButtonStyle()
  }

  private func applySplitModeButtonStyle() {
    var config: UIButton.Configuration = if #available(iOS 26.0, *) { .glass() } else { .gray() }
    config.cornerStyle = .capsule
    config.image = UIImage(
      systemName: splitModeEnabled ? "rectangle.split.2x1" : "rectangle",
      withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold)
    )
    if splitModeCompact {
      config.title = nil
      config.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 8, bottom: 0, trailing: 8)
    } else {
      config.title = splitModeEnabled ? "自动双列" : "点击单列"
      config.imagePadding = 5
      config.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 10, bottom: 0, trailing: 12)
      config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
        var out = incoming
        out.font = TiebaSimpleText.font(size: 12, weight: .semibold)
        return out
      }
    }
    config.baseForegroundColor = splitModeEnabled
      ? TiebaChromeTheme.current.tint
      : TiebaExploreSurface.readablePrimary.withAlphaComponent(0.72)
    splitModeButton.configuration = config
    splitModeButton.accessibilityLabel = splitModeEnabled
      ? "当前为自动双列分栏（新版），点击切换为点击单列（旧版）"
      : "当前为点击单列（旧版），点击切换为自动双列分栏（新版）"
  }

  /// AX 下标题与分段改为纵向，分段占满宽度；标准字号保留标题在左、分段在右。
  private func updateHeaderLayout(animated: Bool) {
    let accessibilityLayout = traitCollection.preferredContentSizeCategory.isAccessibilityCategory
    NSLayoutConstraint.deactivate(compactHeaderConstraints)
    NSLayoutConstraint.deactivate(accessibilityHeaderConstraints)
    NSLayoutConstraint.activate(
      accessibilityLayout ? accessibilityHeaderConstraints : compactHeaderConstraints
    )
    titleLabel.font = TiebaSimpleText.font(size: 28, weight: .semibold)
    segmented.invalidateIntrinsicContentSize()
    guard animated, UIAccessibility.isReduceMotionEnabled == false else {
      view.setNeedsLayout()
      return
    }
    TiebaAnimation.animate(
      curve: .easeOut,
      duration: TiebaAnimationDuration.stateChange,
      options: [.beginFromCurrentState, .allowUserInteraction],
      animations: {
        self.view.layoutIfNeeded()
      }
    )
  }

  @objc private func handleSegmentChange() {
    let index = segmented.selectedSegmentIndex
    guard index >= 0, index < segments.count else { return }
    TiebaSceneHaptics.fire("segment")
    goToPage(index)
  }

  private func goToPage(_ index: Int) {
    if isPaging {
      pendingIndex = index
      return
    }
    guard index != activeIndex else { return }
    isPaging = true
    pager.view.isUserInteractionEnabled = false
    pager.setViewControllers(
      [segments[index]],
      direction: index > activeIndex ? .forward : .reverse,
      animated: view.window != nil && !UIAccessibility.isReduceMotionEnabled
    ) { [weak self] _ in
      self?.pager.view.isUserInteractionEnabled = true
      self?.finishPaging()
    }
  }

  private func finishPaging() {
    isPaging = false
    guard let visible = pager.viewControllers?.first,
          let index = segments.firstIndex(of: visible) else { return }
    activeIndex = index
    (visible as? TiebaExploreFeedViewController)?.handleBecameVisible()
    updateChrome(for: index, animated: false)
    pager.view.subviews.compactMap { $0 as? UIScrollView }.first?.scrollsToTop = false
    if let scroll = activeScrollView {
      scroll.scrollsToTop = true
      setContentScrollView(scroll, for: .top)
      setContentScrollView(scroll, for: .bottom)
    }
    if let pendingIndex {
      self.pendingIndex = nil
      goToPage(pendingIndex)
    }
    if !isPaging {
      segmented.setSelectedSegmentIndex(index, animated: view.window != nil, notify: false)
    }
  }

  private func configureChromeReporting() {
    let forwardOpenThread: (String, String?, String?, String?) -> Bool = { [weak self] tid, pid, forumName, forumId in
      self?.onOpenThread?(tid, pid, forumName, forumId) ?? false
    }
    personalized.onOpenThread = forwardOpenThread
    concern.onOpenThread = forwardOpenThread
    hot.onOpenThread = forwardOpenThread
    personalized.onChromeScrollChange = { [weak self] offsetY in
      guard let self, self.activeIndex == 0 else { return }
      self.handleChildScroll(offsetY)
    }
    concern.onChromeScrollChange = { [weak self] offsetY in
      guard let self, self.activeIndex == 1 else { return }
      self.handleChildScroll(offsetY)
    }
    hot.onChromeScrollChange = { [weak self] offsetY in
      guard let self, self.activeIndex == 2 else { return }
      self.handleChildScroll(offsetY)
    }
  }

  /// 只跨阈值时改一次 transform / alpha；不在滚动回调里 setNeedsLayout/layoutIfNeeded。
  private func handleChildScroll(_ offsetY: CGFloat) {
    let shouldCompact = chromeIsCompact ? offsetY > 4 : offsetY > 22
    guard shouldCompact != chromeIsCompact else { return }
    chromeIsCompact = shouldCompact
    segmented.setChromeCompact(shouldCompact, animated: true)
  }

  /// 切到新子页时同步它的既有滚动位置：新页若停留在下方，chrome 不会先展开再收。
  private func updateChrome(for index: Int, animated: Bool) {
    let offsetY: CGFloat
    switch index {
    case 0: offsetY = personalized.chromeScrollOffsetY
    case 1: offsetY = concern.chromeScrollOffsetY
    default: offsetY = hot.chromeScrollOffsetY
    }
    let shouldCompact = chromeIsCompact ? offsetY > 4 : offsetY > 22
    guard shouldCompact != chromeIsCompact else { return }
    chromeIsCompact = shouldCompact
    segmented.setChromeCompact(shouldCompact, animated: animated)
  }

}

extension TiebaExploreViewController: UIPageViewControllerDataSource, UIPageViewControllerDelegate {
  func pageViewController(
    _ pageViewController: UIPageViewController, viewControllerBefore viewController: UIViewController
  ) -> UIViewController? {
    guard let index = segments.firstIndex(of: viewController), index > 0 else { return nil }
    return segments[index - 1]
  }

  func pageViewController(
    _ pageViewController: UIPageViewController, viewControllerAfter viewController: UIViewController
  ) -> UIViewController? {
    guard let index = segments.firstIndex(of: viewController), index + 1 < segments.count else { return nil }
    return segments[index + 1]
  }

  func pageViewController(
    _ pageViewController: UIPageViewController, willTransitionTo pendingViewControllers: [UIViewController]
  ) {
    isPaging = true
  }

  func pageViewController(
    _ pageViewController: UIPageViewController, didFinishAnimating finished: Bool,
    previousViewControllers: [UIViewController], transitionCompleted completed: Bool
  ) {
    finishPaging()
  }
}
