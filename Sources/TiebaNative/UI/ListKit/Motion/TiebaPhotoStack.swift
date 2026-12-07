import UIKit

nonisolated enum TiebaPhotoStackLayout {
  static let cornerRadius: CGFloat = 16

  static func cardSize(aspect: CGFloat, columnWidth: CGFloat) -> CGSize {
    let width = max(1, min(columnWidth - 44, 380))
    let ratio = min(max(aspect, 0.5), 2.25)
    let height = min(width / ratio, 336)
    return CGSize(width: (height * ratio).rounded(), height: height.rounded())
  }

  static func height(for sizes: [CGSize]) -> CGFloat? {
    sizes.map(\.height).max().map { $0 + 16 }
  }
}

/// 帖内外共用的轮播。宿主提供卡片视图，保留各自的取图、GIF 和菜单行为。
final class TiebaPhotoStack: UIView, UIGestureRecognizerDelegate, TiebaHorizontalGestureHost {
  @MainActor struct Card {
    let view: UIView
    let opacity: CGFloat
    let onRemove: () -> Void

    init(_ view: UIView, onRemove: @escaping () -> Void) {
      self.view = view
      self.opacity = view.alpha
      self.onRemove = onRemove
    }
  }
  private let pan = UIPanGestureRecognizer()
  private let counter = UIVisualEffectView(effect: UIBlurEffect(style: .systemThickMaterial))
  private let countLabel = UILabel()
  private let controls = UIVisualEffectView(effect: UIBlurEffect(style: .systemThickMaterial))
  private let previousButton = UIButton(type: .system)
  private let nextButton = UIButton(type: .system)
  private(set) var items: [Int: Card] = [:]
  private var sizes: [CGSize] = []
  private var makeCard: ((Int, CGSize) -> Card?)?
  var onPageSettled: (() -> Void)?
  var onAccessibilityOpen: ((Int) -> Void)?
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

  func configure(sizes: [CGSize], makeCard: @escaping (Int, CGSize) -> Card?) {
    self.sizes = sizes
    self.makeCard = makeCard
    setNeedsLayout()
  }

  func reset(startingAt index: Int = 0) {
    animator?.invalidate()
    animator = nil
    sizes = []
    makeCard = nil
    for item in items.values {
      item.onRemove()
      item.view.removeFromSuperview()
    }
    items.removeAll()
    position = CGFloat(index)
    currentIndex = index
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    render()
  }

  private func render() {
    let count = sizes.count
    guard count > 1, let makeCard, bounds.width > 0 else { return }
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
      let card: Card
      if let existing = items[index] {
        card = existing
      } else {
        guard let newCard = makeCard(index, sizes[index]) else { continue }
        card = newCard
        insertSubview(card.view, belowSubview: counter)
        items[index] = card
      }
      let item = card.view
      let depth = min(distance, 1)
      let direction: CGFloat = offset < 0 ? -1 : 1
      // 两图时，后卡在两侧滑动的静止端都落在右后方。
      let side = count == 2 ? depth : direction * depth
      let reach = UIAccessibility.isReduceMotionEnabled ? 0 : min(bounds.width * 0.22, 72)
      let x = 20 * side + direction * sin(depth * .pi) * reach
      let scale = 1 - 0.10 * depth
      item.bounds = CGRect(origin: .zero, size: sizes[index])
      item.center = CGPoint(x: bounds.midX + x, y: bounds.midY + 5 * depth)
      item.transform = CGAffineTransform(rotationAngle: 0.065 * side).scaledBy(x: scale, y: scale)
      item.alpha = card.opacity * (1 - 0.22 * depth) * max(0, min(1, (1.5 - distance) * 2))
      item.layer.zPosition = 2 - distance
      item.isUserInteractionEnabled = index == currentIndex
    }
    for index in items.keys.filter({ !visible.contains($0) }) {
      guard let item = items.removeValue(forKey: index) else { continue }
      item.onRemove()
      item.view.removeFromSuperview()
    }
    guard let front = items[currentIndex]?.view else { return }
    let frame = front.frame
    countLabel.text = "\(currentIndex + 1)/\(count)"
    if isAccessibilityElement { accessibilityValue = "第\(currentIndex + 1)张，共\(count)张" }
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
    guard index == currentIndex, let item = items[index]?.view else { return nil }
    return item.frame.intersection(bounds)
  }

  override func accessibilityActivate() -> Bool {
    guard let onAccessibilityOpen else { return super.accessibilityActivate() }
    onAccessibilityOpen(currentIndex)
    return true
  }

  override func accessibilityIncrement() { step(1) }
  override func accessibilityDecrement() { step(-1) }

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
      self.onPageSettled?()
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
