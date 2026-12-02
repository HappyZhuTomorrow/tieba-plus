import JXPhotoBrowser
import UIKit

final class TiebaPhotoBrowserChromeOverlay: UIView, JXPhotoBrowserOverlay {
  var onClose: (() -> Void)?
  var onAction: ((TiebaPhotoBrowserAction) -> Void)?
  var onPageChanged: ((Int) -> Void)?

  private let closeButton = UIButton(type: .system)
  private let moreButton = UIButton(type: .system)
  private let title: String?
  private var total = 0
  private var page = 0

  init(title: String?) {
    self.title = title
    super.init(frame: .zero)
    overrideUserInterfaceStyle = .dark
    configure(closeButton, symbol: "xmark", label: "关闭图片查看器")
    configure(moreButton, symbol: "ellipsis", label: "更多图片操作")
    closeButton.addAction(UIAction { [weak self] _ in
      TiebaSceneHaptics.fire("press")
      self?.onClose?()
    }, for: .touchUpInside)
    moreButton.menu = TiebaPhotoBrowserAction.menu { [weak self] action in self?.onAction?(action) }
    moreButton.showsMenuAsPrimaryAction = true
  }

  required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

  private func configure(_ button: UIButton, symbol: String, label: String) {
    var config: UIButton.Configuration
    if #available(iOS 26.0, *) {
      config = .glass()
    } else {
      config = .plain()
      config.background.visualEffect = UIBlurEffect(style: .systemThinMaterialDark)
      config.background.strokeColor = UIColor.white.withAlphaComponent(0.14)
      config.background.strokeWidth = 1
    }
    config.cornerStyle = .capsule
    config.baseForegroundColor = .white
    config.image = UIImage(systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 17, weight: .semibold))
    config.contentInsets = .zero
    button.configuration = config
    button.accessibilityLabel = label
    button.isPointerInteractionEnabled = true
    button.translatesAutoresizingMaskIntoConstraints = false
    addSubview(button)
    NSLayoutConstraint.activate([
      button.widthAnchor.constraint(equalToConstant: 44),
      button.heightAnchor.constraint(equalToConstant: 44),
    ])
  }

  func setup(with browser: JXPhotoBrowserViewController) {
    let host = browser.view!
    let safe = host.safeAreaLayoutGuide
    translatesAutoresizingMaskIntoConstraints = false
    NSLayoutConstraint.activate([
      leadingAnchor.constraint(equalTo: host.leadingAnchor),
      trailingAnchor.constraint(equalTo: host.trailingAnchor),
      topAnchor.constraint(equalTo: host.topAnchor),
      bottomAnchor.constraint(equalTo: host.bottomAnchor),
      closeButton.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 16),
      closeButton.topAnchor.constraint(equalTo: safe.topAnchor, constant: 8),
      moreButton.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -16),
      moreButton.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -12),
    ])
  }

  override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
    let hit = super.hitTest(point, with: event)
    return hit === self ? nil : hit
  }

  func reloadData(numberOfItems: Int, pageIndex: Int) {
    total = numberOfItems
    page = pageIndex
    updateAccessibility()
  }

  func didChangedPageIndex(_ index: Int) {
    guard index != page else { return }
    page = index
    updateAccessibility()
    onPageChanged?(index)
  }

  private func updateAccessibility() {
    let position = total > 1 ? "第 \(page + 1) 张，共 \(total) 张" : nil
    moreButton.accessibilityValue = [title, position].compactMap { $0 }.joined(separator: "，")
  }

  func setVisible(_ visible: Bool, animated: Bool) {
    isUserInteractionEnabled = visible
    accessibilityElementsHidden = !visible
    UIView.animate(
      withDuration: animated && !UIAccessibility.isReduceMotionEnabled ? 0.18 : 0,
      delay: 0, options: [.beginFromCurrentState, .allowUserInteraction]
    ) { self.alpha = visible ? 1 : 0 }
  }
}
