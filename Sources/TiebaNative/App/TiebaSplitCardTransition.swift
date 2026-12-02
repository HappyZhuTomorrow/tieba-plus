import UIKit

/// 双列容器不压导航栈。先捕获出发位置，再落定列宽，最后在两者之间展开卡片。
@MainActor
final class TiebaSplitCardTransition {
  private var overlay: UIView?
  private weak var coveredPane: UIView?
  private var source: TiebaCardSource?

  func open(_ pane: UIView, in host: UIView, from source: TiebaCardSource?, layout: () -> Void) {
    self.source = source
    transition(pane, in: host, opening: true, animated: true, layout: layout)
  }

  func close(_ pane: UIView, in host: UIView, animated: Bool, layout: () -> Void) {
    transition(pane, in: host, opening: false, animated: animated, layout: layout)
    source = nil
  }

  private func transition(_ pane: UIView, in host: UIView, opening: Bool, animated: Bool, layout: () -> Void) {
    overlay?.removeFromSuperview()
    overlay = nil
    coveredPane?.layer.opacity = 1
    coveredPane = nil
    guard animated, !UIAccessibility.isReduceMotionEnabled, host.window != nil else {
      layout()
      return
    }

    func capture(_ view: UIView?, afterUpdates: Bool) -> (CGRect, UIView)? {
      guard let view, view.window === host.window, !view.isHidden, !view.bounds.isEmpty else { return nil }
      let rect = view.convert(view.bounds, to: host)
      guard rect.intersects(host.bounds), let image = view.snapshotView(afterScreenUpdates: afterUpdates) else {
        return nil
      }
      return (rect, image)
    }

    let before = capture(opening ? source?() : pane, afterUpdates: false)
    layout()
    let after = capture(opening ? pane : source?(), afterUpdates: true)
    let card = opening ? before : after
    guard let (full, detail) = opening ? after : before else { return }
    let compact = card?.0 ?? full.insetBy(dx: full.width * 0.16, dy: full.height * 0.16)
    let stage = UIView()
    stage.isUserInteractionEnabled = false
    stage.clipsToBounds = true
    stage.layer.cornerCurve = .continuous
    stage.addSubview(detail)
    if let image = card?.1 { stage.addSubview(image) }
    host.addSubview(stage)
    overlay = stage
    if opening {
      coveredPane = pane
      pane.layer.opacity = 0
    }

    func expand(_ expanded: Bool) {
      stage.frame = expanded ? full : compact
      stage.alpha = expanded || card != nil ? 1 : 0
      stage.layer.cornerRadius = expanded ? 0 : 16
      let scale = stage.bounds.width / full.width
      detail.frame = CGRect(origin: .zero, size: CGSize(width: stage.bounds.width, height: full.height * scale))
      card?.1.frame = stage.bounds
      card?.1.alpha = expanded ? 0 : 1
    }
    expand(!opening)
    UIView.animate(withDuration: 0.36, delay: 0, usingSpringWithDamping: 1, initialSpringVelocity: 0,
                   options: [.allowUserInteraction, .beginFromCurrentState]) {
      expand(opening)
    } completion: { [weak self] _ in
      stage.removeFromSuperview()
      guard let self, self.overlay === stage else { return }
      self.coveredPane?.layer.opacity = 1
      self.coveredPane = nil
      self.overlay = nil
    }
  }
}
