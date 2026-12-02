import UIKit

typealias TiebaCardSource = @MainActor () -> UIView?

/// 行、头像、按钮的选择回调可以经过多层路由。来源仅在本次同步回调期间有效，
/// 对应的目标控制器保存自己的 provider，返回时重新解析可见视图。
@MainActor
enum TiebaCardTransition {
  private(set) static var selection: TiebaCardSource?

  static func withSource(_ source: @escaping TiebaCardSource, perform action: () -> Void) {
    let previous = selection
    selection = source
    defer { selection = previous }
    action()
  }
}

/// iOS 17 以及无可见来源时使用。裁剪窗口从卡片扩展到整页，文字始终等比缩放。
@MainActor
final class TiebaCardAnimator: NSObject, UIViewControllerAnimatedTransitioning {
  private let opening: Bool
  private let source: TiebaCardSource
  private var running: UIViewPropertyAnimator?

  init(opening: Bool, source: @escaping TiebaCardSource) {
    self.opening = opening
    self.source = source
  }

  func transitionDuration(using context: UIViewControllerContextTransitioning?) -> TimeInterval {
    UIAccessibility.isReduceMotionEnabled ? 0.16 : 0.38
  }

  func animateTransition(using context: UIViewControllerContextTransitioning) {
    interruptibleAnimator(using: context).startAnimation()
  }

  func interruptibleAnimator(using context: UIViewControllerContextTransitioning) -> UIViewImplicitlyAnimating {
    if let running { return running }
    let container = context.containerView
    let fromVC = context.viewController(forKey: .from)!
    let toVC = context.viewController(forKey: .to)!
    let from = context.view(forKey: .from) ?? fromVC.view!
    let to = context.view(forKey: .to) ?? toVC.view!
    let full = opening ? context.finalFrame(for: toVC) : from.frame
    to.frame = context.finalFrame(for: toVC)
    if opening { container.addSubview(to) } else { container.insertSubview(to, belowSubview: from) }
    to.layoutIfNeeded()

    let detail = opening ? to : from
    let stage = UIView(frame: full)
    stage.clipsToBounds = true
    stage.layer.cornerCurve = .continuous
    stage.backgroundColor = detail.backgroundColor
    container.addSubview(stage)
    stage.addSubview(detail)
    detail.frame = CGRect(origin: .zero, size: full.size)

    let card = source()
    let sourceRect = card.map { $0.convert($0.bounds, to: container) } ?? .zero
    let anchored = card?.window != nil && card?.window === container.window
      && sourceRect.width > 0 && sourceRect.height > 0 && sourceRect.intersects(full)
    let rect = anchored ? sourceRect : full.insetBy(dx: full.width * 0.16, dy: full.height * 0.16)
    let zoom = !UIAccessibility.isReduceMotionEnabled && full.width > 0
    let preview = zoom && anchored ? card?.snapshotView(afterScreenUpdates: false) : nil
    if let preview { stage.addSubview(preview) }
    func setExpanded(_ expanded: Bool) {
      let compact = zoom && !expanded
      let scale = compact ? rect.width / full.width : 1
      stage.frame = compact ? rect : full
      stage.layer.cornerRadius = compact ? (anchored ? (card?.layer.cornerRadius ?? 0) : 18) : 0
      detail.transform = CGAffineTransform(scaleX: scale, y: scale)
      detail.center = CGPoint(x: full.width * scale / 2, y: full.height * scale / 2)
      stage.alpha = expanded || (zoom && anchored) ? 1 : 0
      preview?.frame = stage.bounds
      preview?.alpha = expanded ? 0 : 1
    }
    setExpanded(!opening)
    let animator = UIViewPropertyAnimator(duration: transitionDuration(using: context), dampingRatio: 1)
    animator.addAnimations { [opening] in setExpanded(opening) }
    animator.addCompletion { [opening] _ in
      let completed = !context.transitionWasCancelled
      detail.transform = .identity
      if opening == completed {
        container.addSubview(detail)
        detail.frame = full
      } else {
        detail.removeFromSuperview()
      }
      stage.removeFromSuperview()
      if !completed { to.removeFromSuperview() }
      context.completeTransition(completed)
    }
    running = animator
    return animator
  }
}
