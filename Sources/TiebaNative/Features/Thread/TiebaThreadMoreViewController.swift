import UIKit

/// 帖子「更多」路由。与帖子底栏的原生菜单共享选项、选中状态和动作。
///
/// 点行先收起 sheet；本页 viewDidDisappear（收起转场结束）时经 TiebaThreadMoreSignal
/// 把动作交给帖子页（原 DeviceEventEmitter 通道的原生替身）。
final class TiebaThreadMoreViewController: UIViewController {
  private let threadId: String
  private let canDelete: Bool
  private let seeLz: Bool
  private let sort: TiebaThreadSort
  private let form = TiebaFormListView(frame: .zero)
  /// 选中动作暂存：等本页 viewDidDisappear（收起转场结束）再经 signal 发出。
  private var pendingAction: TiebaThreadMoreSignal.Action?

  init(threadId: String, canDelete: Bool, seeLz: Bool, sort: TiebaThreadSort) {
    self.threadId = threadId
    self.canDelete = canDelete
    self.seeLz = seeLz
    self.sort = sort
    super.init(nibName: nil, bundle: nil)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .systemGroupedBackground
    form.translatesAutoresizingMaskIntoConstraints = false
    form.isDark = TiebaChromeTheme.current.dark
    form.onRowPress = { [weak self] id in self?.handleRowPress(id) }
    form.onPick = { [weak self] group, value in
      guard group == "sort" else { return }
      self?.handleRowPress(group, value: value)
    }
    view.addSubview(form)
    NSLayoutConstraint.activate([
      form.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      form.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      form.topAnchor.constraint(equalTo: view.topAnchor),
      form.bottomAnchor.constraint(equalTo: view.bottomAnchor),
    ])
    form.sections = Self.sections(canDelete: canDelete, seeLz: seeLz, sort: sort)
  }

  static func menuGroups(
    canDelete: Bool, seeLz: Bool, sort: TiebaThreadSort,
    onSelect: @escaping (TiebaThreadMoreSignal.Action) -> Void
  ) -> [UIMenuElement] {
    sections(canDelete: canDelete, seeLz: seeLz, sort: sort).map { section in
      let items = section.rows.compactMap { row -> UIAction? in
        guard let action = Self.action(for: row.id, value: row.value) else { return nil }
        return UIAction(
          title: row.title, image: row.icon.flatMap { UIImage(systemName: $0) },
          attributes: row.destructive ? .destructive : [], state: row.selected ? .on : .off
        ) { _ in onSelect(action) }
      }
      return UIMenu(options: .displayInline, children: items)
    }
  }

  private static func sections(canDelete: Bool, seeLz: Bool, sort: TiebaThreadSort) -> [TiebaFormSection] {
    let browsing = [
      TiebaFormRow(
        id: "seeLz",
        kind: .link,
        title: seeLz ? "只看楼主（开启）" : "只看楼主",
        icon: seeLz ? "person.fill" : "person",
        iconTint: TiebaFormColor.resolve("#5856D6")
      ),
      TiebaFormRow(
        id: "jump",
        kind: .link,
        title: "跳转页码",
        icon: "arrow.right.to.line",
        iconTint: TiebaFormColor.resolve("#5856D6")
      ),
    ]
    // 排序 = 三档直接选（与帖子页那颗药丸同一套语义），当前档打勾；不再是"点一次换一档"。
    let sortRows = TiebaThreadSort.allCases.map { option in
      TiebaFormRow(
        id: "sort",
        kind: .option,
        title: option.title,
        value: String(option.rawValue),
        selected: option == sort
      )
    }
    let actions = [
      TiebaFormRow(
        id: "share",
        kind: .link,
        title: "分享",
        icon: "square.and.arrow.up",
        iconTint: TiebaFormColor.resolve("#0A84FF")
      ),
      TiebaFormRow(
        id: "copyLink",
        kind: .link,
        title: "复制链接",
        icon: "link",
        iconTint: TiebaFormColor.resolve("#0A84FF")
      ),
    ]
    var result = [
      TiebaFormSection(title: "浏览", rows: browsing),
      TiebaFormSection(title: "排序", rows: sortRows),
      TiebaFormSection(title: "分享", rows: actions),
    ]
    if canDelete {
      result.append(
        TiebaFormSection(
          title: "管理",
          rows: [
            TiebaFormRow(
              id: "delete",
              kind: .link,
              title: "删除帖子",
              icon: "trash",
              iconTint: .systemRed,
              destructive: true
            )
          ]
        )
      )
    }
    return result
  }

  /// 收起转场已结束（viewDidDisappear 在 dismiss 动画完成后才到）才把动作交给
  /// 帖子页：接收侧收到即可直接 present（新窗口不会被收起中的转场静默拒绝）。
  override func viewDidDisappear(_ animated: Bool) {
    super.viewDidDisappear(animated)
    guard let action = pendingAction else { return }
    pendingAction = nil
    TiebaThreadMoreSignal.shared.post(threadId: threadId, action: action)
  }

  private static func action(for id: String, value: String?) -> TiebaThreadMoreSignal.Action? {
    switch id {
    case "seeLz": return .seeLz
    case "jump": return .jump
    case "share": return .share
    case "copyLink": return .copyLink
    case "delete": return .delete
    case "sort":
      guard let value, let raw = Int(value), let sort = TiebaThreadSort(rawValue: raw) else { return nil }
      return .selectSort(sort)
    default: return nil
    }
  }

  private func handleRowPress(_ id: String, value: String? = nil) {
    guard let action = Self.action(for: id, value: value) else { return }
    TiebaSceneHaptics.fire("press")
    pendingAction = action
    TiebaNavigator.shared.dismissPresented(animated: true)
  }
}
