import PhotosUI
import UIKit

/// 回帖选图共用一个系统照片网格，改变面板高度时保留选择和浏览位置。
final class TiebaReplyPhotoPanel: UIViewController, PHPickerViewControllerDelegate {
  private let picker: PHPickerViewController
  private let onFinish: ([PHPickerResult]) -> Void
  private let back = UIButton(type: .system)
  private let expand = UIButton(type: .system)
  private let add = UIButton(type: .system)
  private var selection: [PHPickerResult] = []
  private var halfConstraints: [NSLayoutConstraint] = []
  private var fullConstraints: [NSLayoutConstraint] = []
  private var expanded = false

  init(limit: Int, onFinish: @escaping ([PHPickerResult]) -> Void) {
    var config = PHPickerConfiguration()
    config.filter = .images
    config.selectionLimit = limit
    config.selection = .continuousAndOrdered
    config.disabledCapabilities = [.selectionActions]
    config.edgesWithoutContentMargins = .all
    config.preferredAssetRepresentationMode = .current
    picker = PHPickerViewController(configuration: config)
    self.onFinish = onFinish
    super.init(nibName: nil, bundle: nil)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .secondarySystemGroupedBackground
    view.layer.cornerCurve = .continuous
    view.layer.cornerRadius = 24
    view.clipsToBounds = true

    picker.delegate = self
    addChild(picker)
    picker.view.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(picker.view)
    picker.didMove(toParent: self)

    var button: UIButton.Configuration = if #available(iOS 26.0, *) { .glass() } else { .gray() }
    button.cornerStyle = .capsule
    button.image = UIImage(systemName: "chevron.backward")
    back.configuration = button
    back.accessibilityLabel = "返回回帖"
    back.addTarget(self, action: #selector(goBack), for: .touchUpInside)
    button.image = nil
    button.title = "所有照片"
    expand.configuration = button
    expand.accessibilityHint = "展开为全屏相册"
    expand.addTarget(self, action: #selector(showAllPhotos), for: .touchUpInside)
    var confirm = UIButton.Configuration.filled()
    confirm.cornerStyle = .capsule
    confirm.baseBackgroundColor = TiebaChromeTheme.current.tint
    add.configuration = confirm
    add.isHidden = true
    add.addTarget(self, action: #selector(confirmSelection), for: .touchUpInside)

    let actions = UIStackView(arrangedSubviews: [back, UIView(), expand, add])
    actions.spacing = 8
    actions.alignment = .center
    actions.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(actions)
    let safe = view.safeAreaLayoutGuide
    NSLayoutConstraint.activate([
      picker.view.topAnchor.constraint(equalTo: safe.topAnchor),
      picker.view.leadingAnchor.constraint(equalTo: safe.leadingAnchor),
      picker.view.trailingAnchor.constraint(equalTo: safe.trailingAnchor),
      picker.view.bottomAnchor.constraint(equalTo: actions.topAnchor),
      actions.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 12),
      actions.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -12),
      actions.bottomAnchor.constraint(equalTo: safe.bottomAnchor),
      actions.heightAnchor.constraint(greaterThanOrEqualToConstant: 52),
      back.widthAnchor.constraint(greaterThanOrEqualToConstant: 44),
      back.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),
      expand.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),
      add.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),
    ])
  }

  func attach(to container: UIView) {
    let safe = container.safeAreaLayoutGuide
    halfConstraints = [
      view.topAnchor.constraint(equalTo: safe.centerYAnchor),
      view.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 8),
      view.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -8),
    ]
    fullConstraints = [
      view.topAnchor.constraint(equalTo: container.topAnchor),
      view.leadingAnchor.constraint(equalTo: container.leadingAnchor),
      view.trailingAnchor.constraint(equalTo: container.trailingAnchor),
    ]
    NSLayoutConstraint.activate(halfConstraints + [view.bottomAnchor.constraint(equalTo: container.bottomAnchor)])
  }

  func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
    selection = results
    add.configuration?.title = "添加（\(results.count)）"
    add.isHidden = results.isEmpty
  }

  @objc private func showAllPhotos() { setExpanded(true) }

  @objc private func goBack() {
    if expanded { setExpanded(false) } else { onFinish([]) }
  }

  @objc private func confirmSelection() {
    guard !selection.isEmpty else { return }
    onFinish(selection)
  }

  private func setExpanded(_ next: Bool) {
    guard expanded != next, let container = view.superview else { return }
    container.layoutIfNeeded()
    expanded = next
    NSLayoutConstraint.deactivate(next ? halfConstraints : fullConstraints)
    NSLayoutConstraint.activate(next ? fullConstraints : halfConstraints)
    var update = PHPickerConfiguration.Update()
    update.edgesWithoutContentMargins = next ? .bottom : .all
    picker.updatePicker(using: update)
    expand.isHidden = next
    back.accessibilityLabel = next ? "返回半屏相册" : "返回回帖"
    UIView.animate(withDuration: UIAccessibility.isReduceMotionEnabled ? 0 : 0.28, delay: 0,
                   options: [.beginFromCurrentState, .allowUserInteraction, .curveEaseInOut]) {
      self.view.layer.cornerRadius = next ? 0 : 24
      container.layoutIfNeeded()
    }
    UIAccessibility.post(notification: .layoutChanged, argument: back)
  }
}
