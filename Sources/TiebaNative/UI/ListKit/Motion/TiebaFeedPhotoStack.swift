import UIKit

/// 帖子列表里的多图轮播。位置是连续页码，越过首尾时循环，仅挂载前景和邻图。
final class TiebaFeedPhotoStack: UIView, UIGestureRecognizerDelegate, TiebaHorizontalGestureHost {
  private let pan = UIPanGestureRecognizer()
  private let counter = UIVisualEffectView(effect: UIBlurEffect(style: .systemThickMaterial))
  private let countLabel = UILabel()
  private let controls = UIVisualEffectView(effect: UIBlurEffect(style: .systemThickMaterial))
  private let previousButton = UIButton(type: .system)
  private let nextButton = UIButton(type: .system)
  private var items: [Int: TiebaFeedRowMediaItemView] = [:]
  private weak var row: TiebaFeedRowView?
  private var position: CGFloat = 0
  private var dragStart: CGFloat = 0
  private var animator: TiebaDisplayLinkAnimator?
  private(set) var currentIndex = 0

  override init(frame: CGRect) {
    super.init(frame: frame)
    clipsToBounds = true
    pan.maximumNumberOfTouches = 1
    pan.delegate = self
    pan.addTarget(self, action: #selector(dragged))
    addGestureRecognizer(pan)
    for pill in [counter, controls] {
      pill.clipsToBounds = true
      addSubview(pill)
    }
    counter.isUserInteractionEnabled = false
    countLabel.font = .monospacedDigitSystemFont(ofSize: 11, weight: .semibold)
    countLabel.textAlignment = .center
    counter.contentView.addSubview(countLabel)
    for (button, symbol) in [(previousButton, "chevron.left"), (nextButton, "chevron.right")] {
      button.setImage(UIImage(systemName: symbol, withConfiguration:
        UIImage.SymbolConfiguration(pointSize: 12, weight: .bold)), for: .normal)
      button.tintColor = .label
      button.addTarget(self, action: #selector(stepped(_:)), for: .touchUpInside)
      controls.contentView.addSubview(button)
    }
  }

  required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

  func configure(row: TiebaFeedRowView) {
    self.row = row
    for item in items.values { item.palette = row.palette }
    setNeedsLayout()
  }

  func reset() {
    animator?.invalidate()
    animator = nil
    row = nil
    for item in items.values {
      item.prepareForReuse()
      item.removeFromSuperview()
    }
    items.removeAll()
    position = 0
    currentIndex = 0
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    render()
  }

  private func render() {
    guard let row, let model = row.model, model.mediaIsStack, bounds.width > 0 else { return }
    let count = model.media.count
    let nearest = Int(position.rounded())
    currentIndex = (nearest % count + count) % count
    let base = Int(floor(position))
    var visible = Set<Int>()
    // 按距离从近到远取槽位，两图时绕回来的同一张后卡只画一次。
    let slots = (base - 1...base + 2).sorted { abs(CGFloat($0) - position) < abs(CGFloat($1) - position) }
    for slot in slots {
      let offset = CGFloat(slot) - position
      let distance = abs(offset)
      let index = (slot % count + count) % count
      guard distance < 1.5, visible.insert(index).inserted else { continue }
      let item: TiebaFeedRowMediaItemView
      if let existing = items[index] {
        item = existing
      } else {
        item = TiebaFeedRowMediaItemView()
        item.palette = row.palette
        item.configure(media: model.media[index], isVideoPoster: false, remainingCount: 0,
                       cornerRadius: model.mediaCornerRadius, contentMode: .scaleAspectFill,
                       imageContextMenu: model.showsImageContextMenu, contextMenuIndex: index,
                       onMenuAction: { [weak row] in row?.onMediaMenuAction?($0, $1) },
                       onPreviewCommit: { [weak row] in row?.onMediaOpen?($0) })
        item.badgeBottomInset = 40
        insertSubview(item, belowSubview: counter)
        items[index] = item
        item.load(model.mediaRequest(at: index, scale: max(traitCollection.displayScale, 1)))
      }
      let depth = min(distance, 1)
      let direction: CGFloat = offset < 0 ? -1 : 1
      // 两图时，后卡在两侧滑动的静止端都落在右后方。
      let side = count == 2 ? depth : direction * depth
      let reach = UIAccessibility.isReduceMotionEnabled ? 0 : min(bounds.width * 0.22, 72)
      let x = 20 * side + direction * sin(depth * .pi) * reach
      let scale = 1 - 0.10 * depth
      item.bounds = CGRect(origin: .zero, size: model.stackCardSizes[index])
      item.center = CGPoint(x: bounds.midX + x, y: bounds.midY + 5 * depth)
      item.transform = CGAffineTransform(rotationAngle: 0.065 * side).scaledBy(x: scale, y: scale)
      item.alpha = (1 - 0.22 * depth) * max(0, min(1, (1.5 - distance) * 2))
      item.layer.zPosition = 2 - distance
      item.isUserInteractionEnabled = index == currentIndex
    }
    for index in items.keys.filter({ !visible.contains($0) }) {
      guard let item = items.removeValue(forKey: index) else { continue }
      item.prepareForReuse()
      item.removeFromSuperview()
    }
    guard let front = items[currentIndex] else { return }
    let frame = front.frame
    countLabel.text = "\(currentIndex + 1)/\(count)"
    let countWidth = countLabel.intrinsicContentSize.width + 14
    counter.frame = CGRect(x: frame.maxX - countWidth - 8, y: frame.minY + 8, width: countWidth, height: 22)
    countLabel.frame = counter.bounds
    counter.layer.cornerRadius = 11
    controls.frame = CGRect(x: frame.maxX - 80, y: frame.maxY - 38, width: 72, height: 30)
    controls.layer.cornerRadius = 15
    previousButton.frame = CGRect(x: 0, y: 0, width: 36, height: 30)
    nextButton.frame = previousButton.frame.offsetBy(dx: 36, dy: 0)
    counter.layer.zPosition = 3
    controls.layer.zPosition = 3
  }

  func ownsControl(at point: CGPoint) -> Bool { controls.frame.contains(point) }

  func visibleRect(at index: Int) -> CGRect? {
    guard index == currentIndex, let item = items[index] else { return nil }
    return item.frame.intersection(bounds)
  }

  func image(at index: Int) -> UIImage? {
    guard let model = row?.model, model.media.indices.contains(index) else { return nil }
    return items[index]?.loadedImage(for: model.media[index].url)
  }

  override func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
    guard gestureRecognizer === pan else { return super.gestureRecognizerShouldBegin(gestureRecognizer) }
    let velocity = pan.velocity(in: self)
    return abs(velocity.x) > abs(velocity.y) && !ownsControl(at: pan.location(in: self))
  }

  func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                         shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
    guard gestureRecognizer === pan, let scroll = other.view as? UIScrollView,
          other === scroll.panGestureRecognizer else { return false }
    return isDescendant(of: scroll)
  }

  @objc private func dragged() {
    let travel = min(max(bounds.width * 0.65, 100), 215)
    switch pan.state {
    case .began:
      animator?.invalidate()
      animator = nil
      dragStart = position
    case .changed:
      position = dragStart - min(1, max(-1, pan.translation(in: self).x / travel))
      render()
    case .ended:
      let projected = position - pan.velocity(in: self).x * 0.16 / travel
      let start = dragStart.rounded()
      settle(at: min(start + 1, max(start - 1, projected.rounded())))
    case .cancelled, .failed:
      settle(at: dragStart.rounded())
    default:
      break
    }
  }

  @objc private func stepped(_ sender: UIButton) { step(sender === previousButton ? -1 : 1) }

  func step(_ delta: Int) { settle(at: position.rounded() + CGFloat(delta)) }

  private func settle(at target: CGFloat) {
    animator?.invalidate()
    let start = position
    let finish = { [weak self] in
      guard let self else { return }
      self.position = target
      self.render()
      self.animator = nil
      self.row?.updateAccessibilityElements()
    }
    guard !UIAccessibility.isReduceMotionEnabled, abs(start - target) > 0.001 else {
      finish()
      return
    }
    animator = TiebaDisplayLinkAnimator(duration: 0.24, from: 0, to: 1, update: { [weak self] t in
      self?.position = start + (target - start) * (1 - pow(1 - t, 3))
      self?.render()
    }, completion: finish)
  }
}
