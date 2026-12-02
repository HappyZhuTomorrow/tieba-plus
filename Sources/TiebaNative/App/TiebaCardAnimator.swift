import UIKit

typealias TiebaThreadCardSource = @MainActor () -> UIView?

/// iOS 17 的卡片转场。裁剪窗口从卡片扩展到整页，详情里的文字始终等比缩放。
@MainActor
final class TiebaCardAnimator: NSObject, UIViewControllerAnimatedTransitioning {
  private let opening: Bool
  private let source: TiebaThreadCardSource
  private var running: UIViewPropertyAnimator?

  init(opening: Bool, source: @escaping TiebaThreadCardSource) {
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
    let rect = card.map { $0.convert($0.bounds, to: container) } ?? .zero
    let zoom = !UIAccessibility.isReduceMotionEnabled && rect.width > 0 && rect.height > 0
      && full.width > 0 && rect.intersects(container.bounds)
    let preview = zoom ? card?.snapshotView(afterScreenUpdates: false) : nil
    if let preview { stage.addSubview(preview) }
    func setExpanded(_ expanded: Bool) {
      let compact = zoom && !expanded
      let scale = compact ? rect.width / full.width : 1
      stage.frame = compact ? rect : full
      stage.layer.cornerRadius = compact ? (card?.layer.cornerRadius ?? 0) : 0
      detail.transform = CGAffineTransform(scaleX: scale, y: scale)
      detail.center = CGPoint(x: full.width * scale / 2, y: full.height * scale / 2)
      stage.alpha = expanded || zoom ? 1 : 0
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
