import UIKit

/// 楼中楼有自己的导航栈，打开用户资料或登录页后仍能回到同一层回复。
final class TiebaSubpostsPanel: UINavigationController, UIViewControllerTransitioningDelegate {
  override init(rootViewController: UIViewController) {
    super.init(rootViewController: rootViewController)
    modalPresentationStyle = .custom
    transitioningDelegate = self
    let close = UIBarButtonItem(
      image: UIImage(systemName: "chevron.down"), style: .plain, target: self, action: #selector(closePanel)
    )
    close.accessibilityLabel = "关闭楼中楼"
    rootViewController.navigationItem.leftBarButtonItem = close
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

  override func viewDidLoad() {
    super.viewDidLoad()
    navigationBar.tintColor = TiebaChromeTheme.current.navTint
    let swipe = UISwipeGestureRecognizer(target: self, action: #selector(closePanel))
    swipe.direction = .down
    navigationBar.addGestureRecognizer(swipe)
  }

  @objc private func closePanel() { dismiss(animated: true) }

  func presentationController(
    forPresented presented: UIViewController,
    presenting: UIViewController?,
    source: UIViewController
  ) -> UIPresentationController? {
    TiebaSubpostsPresentation(presentedViewController: presented, presenting: presenting)
  }

  func animationController(
    forPresented presented: UIViewController, presenting: UIViewController, source: UIViewController
  ) -> UIViewControllerAnimatedTransitioning? { TiebaPanelSlide(opening: true) }

  func animationController(forDismissed dismissed: UIViewController) -> UIViewControllerAnimatedTransitioning? {
    TiebaPanelSlide(opening: false)
  }
}

private final class TiebaSubpostsPresentation: UIPresentationController {
  private let backdrop = UIControl()

  override var shouldRemovePresentersView: Bool { false }

  override var frameOfPresentedViewInContainerView: CGRect {
    guard let container = containerView else { return .zero }
    let bounds = container.bounds
    let nav = presentingViewController as? UINavigationController ?? presentingViewController.navigationController
    let top: CGFloat
    if let nav, !nav.isNavigationBarHidden, nav.navigationBar.window != nil {
      top = nav.navigationBar.convert(nav.navigationBar.bounds, to: container).maxY
    } else {
      top = bounds.minY + container.safeAreaInsets.top + 44
    }
    let y = min(max(top, bounds.minY), bounds.maxY)
    return CGRect(x: bounds.minX, y: y, width: bounds.width, height: bounds.maxY - y)
  }

  override func presentationTransitionWillBegin() {
    guard let container = containerView else { return }
    backdrop.frame = container.bounds
    backdrop.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    backdrop.addTarget(self, action: #selector(closePanel), for: .touchUpInside)
    container.insertSubview(backdrop, at: 0)
    presentedView?.layer.cornerRadius = 18
    presentedView?.layer.cornerCurve = .continuous
    presentedView?.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
    presentedView?.clipsToBounds = true
  }

  override func containerViewWillLayoutSubviews() {
    super.containerViewWillLayoutSubviews()
    // 用 bounds/center 更新布局，让平移动画在旋转和分屏调整时仍沿底边移动。
    let frame = frameOfPresentedViewInContainerView
    presentedView?.bounds.size = frame.size
    presentedView?.center = CGPoint(x: frame.midX, y: frame.midY)
  }

  @objc private func closePanel() { presentedViewController.dismiss(animated: true) }
}

private final class TiebaPanelSlide: NSObject, UIViewControllerAnimatedTransitioning {
  private let opening: Bool
  init(opening: Bool) { self.opening = opening }

  func transitionDuration(using context: UIViewControllerContextTransitioning?) -> TimeInterval {
    UIAccessibility.isReduceMotionEnabled ? 0.16 : 0.34
  }

  func animateTransition(using context: UIViewControllerContextTransitioning) {
    let key: UITransitionContextViewControllerKey = opening ? .to : .from
    guard let controller = context.viewController(forKey: key), let panel = controller.view else {
      context.completeTransition(false)
      return
    }
    let container = context.containerView
    if opening {
      panel.frame = controller.presentationController?.frameOfPresentedViewInContainerView
        ?? context.finalFrame(for: controller)
      container.addSubview(panel)
    }
    let reduceMotion = UIAccessibility.isReduceMotionEnabled
    let offset = CGAffineTransform(translationX: 0, y: container.bounds.maxY - panel.frame.minY)
    func setOpen(_ open: Bool) {
      panel.transform = open || reduceMotion ? .identity : offset
      panel.alpha = open || !reduceMotion ? 1 : 0
    }
    setOpen(!opening)
    UIView.animate(
      withDuration: transitionDuration(using: context), delay: 0,
      usingSpringWithDamping: 1, initialSpringVelocity: 0, options: [.beginFromCurrentState],
      animations: { [opening] in setOpen(opening) },
      completion: { [opening] _ in
        let completed = !context.transitionWasCancelled
        if opening != completed { panel.removeFromSuperview() }
        setOpen(true)
        context.completeTransition(completed)
      }
    )
  }
}
