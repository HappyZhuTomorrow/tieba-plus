// 「消息」tab 内的「私信」会话列表页：
// 展示本地持久化的私信会话（头像、昵称、最新消息摘要、时间、未读红点），
// 支持下拉刷新同步（CMD 202003）、实时推送刷新（CMD 202006）、左滑删除本地会话，
// 点击进入原生聊天屏 TiebaChatViewController。
import NukeExtensions
import UIKit

/// 「消息」tab 下各分页的统一契约（回复/提到/赞 列表与私信会话列表共用）。
@MainActor
protocol TiebaNotificationsPage: UIViewController {
  var unreadItemCount: Int { get }
  var hasLoadedOnce: Bool { get }
  func resolvedTrackedScrollView() -> UIScrollView?
  func loadIfNeeded()
  func handleBecameVisible()
  func refreshFromReselect()
  func markAllReadLocally()
  @discardableResult
  func scrollToNextUnread() -> Bool
  func screenThemeDidChange()
}

final class TiebaDMListViewController: UIViewController, TiebaNotificationsPage {
  private let statusBanner = UIView()
  private let statusSpinner = UIActivityIndicatorView(style: .medium)
  private let statusLabel = UILabel()
  private let statusActionButton = UIButton(type: .system)
  private var bannerHeightConstraint: NSLayoutConstraint?

  private let tableView = UITableView(frame: .zero, style: .plain)
  private let refreshControl = UIRefreshControl()
  private let stateView = TiebaStateContentView()
  private let pill = TiebaPhotoBrowserPillView()

  private var conversations: [TiebaDMConversation] = []
  private var hasTriggeredInitialSync = false
  private var lastUnreadScrollIndex = -1

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .clear
    buildSubviews()
    applyTheme()
    installObservers()
    reloadLocalData()
  }

  deinit {
    NotificationCenter.default.removeObserver(self)
  }

  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()
    let bottomInset = view.safeAreaInsets.bottom + 16
    if tableView.contentInset.bottom != bottomInset {
      tableView.contentInset = UIEdgeInsets(top: 6, left: 0, bottom: bottomInset, right: 0)
      tableView.verticalScrollIndicatorInsets = UIEdgeInsets(top: 6, left: 0, bottom: bottomInset, right: 0)
    }
  }

  private func buildSubviews() {
    statusBanner.translatesAutoresizingMaskIntoConstraints = false
    statusBanner.clipsToBounds = true
    statusBanner.layer.cornerRadius = 12
    statusBanner.layer.cornerCurve = .continuous
    view.addSubview(statusBanner)

    statusSpinner.translatesAutoresizingMaskIntoConstraints = false
    statusSpinner.hidesWhenStopped = true
    statusBanner.addSubview(statusSpinner)

    statusLabel.translatesAutoresizingMaskIntoConstraints = false
    statusLabel.font = .systemFont(ofSize: 13, weight: .medium)
    statusLabel.numberOfLines = 1
    statusLabel.lineBreakMode = .byTruncatingTail
    statusBanner.addSubview(statusLabel)

    statusActionButton.translatesAutoresizingMaskIntoConstraints = false
    statusActionButton.setTitle("重试", for: .normal)
    statusActionButton.titleLabel?.font = .systemFont(ofSize: 13, weight: .semibold)
    statusActionButton.addTarget(self, action: #selector(handleManualSync), for: .touchUpInside)
    statusBanner.addSubview(statusActionButton)

    tableView.translatesAutoresizingMaskIntoConstraints = false
    tableView.backgroundColor = .clear
    tableView.separatorStyle = .none
    tableView.rowHeight = UITableView.automaticDimension
    tableView.estimatedRowHeight = 76
    tableView.dataSource = self
    tableView.delegate = self
    tableView.register(TiebaDMConversationCell.self, forCellReuseIdentifier: TiebaDMConversationCell.reuseId)
    refreshControl.addTarget(self, action: #selector(handlePullRefresh), for: .valueChanged)
    tableView.refreshControl = refreshControl
    view.addSubview(tableView)

    stateView.translatesAutoresizingMaskIntoConstraints = false
    stateView.isHidden = true
    stateView.onButtonPress = { [weak self] _ in
      self?.handleManualSync()
    }
    view.addSubview(stateView)

    pill.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(pill)

    let bannerHeight = statusBanner.heightAnchor.constraint(equalToConstant: 0)
    bannerHeightConstraint = bannerHeight

    NSLayoutConstraint.activate([
      statusBanner.topAnchor.constraint(equalTo: view.topAnchor, constant: 6),
      statusBanner.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
      statusBanner.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
      bannerHeight,

      statusSpinner.leadingAnchor.constraint(equalTo: statusBanner.leadingAnchor, constant: 12),
      statusSpinner.centerYAnchor.constraint(equalTo: statusBanner.centerYAnchor),

      statusActionButton.trailingAnchor.constraint(equalTo: statusBanner.trailingAnchor, constant: -12),
      statusActionButton.centerYAnchor.constraint(equalTo: statusBanner.centerYAnchor),

      statusLabel.leadingAnchor.constraint(equalTo: statusSpinner.trailingAnchor, constant: 8),
      statusLabel.trailingAnchor.constraint(lessThanOrEqualTo: statusActionButton.leadingAnchor, constant: -8),
      statusLabel.centerYAnchor.constraint(equalTo: statusBanner.centerYAnchor),

      tableView.topAnchor.constraint(equalTo: statusBanner.bottomAnchor),
      tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

      stateView.topAnchor.constraint(equalTo: statusBanner.bottomAnchor),
      stateView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      stateView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      stateView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

      pill.centerXAnchor.constraint(equalTo: view.centerXAnchor),
      pill.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -16),
      pill.widthAnchor.constraint(lessThanOrEqualTo: view.widthAnchor, multiplier: 0.85),
      pill.widthAnchor.constraint(lessThanOrEqualToConstant: TiebaLayout.floatingMaxWidth),
    ])
  }

  private func installObservers() {
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(handleIMUpdate),
      name: TiebaIMClient.didUpdateNotification,
      object: nil
    )
  }

  @objc private func handleIMUpdate() {
    reloadLocalData()
    syncBanner()
  }

  private func applyTheme() {
    let theme = TiebaChromeTheme.current
    statusBanner.backgroundColor = theme.dark ? UIColor(white: 1, alpha: 0.08) : UIColor.secondarySystemBackground
    statusLabel.textColor = .secondaryLabel
    statusActionButton.tintColor = theme.tint
    stateView.isDark = theme.dark
    tableView.reloadData()
  }

  // MARK: - TiebaNotificationsPage

  var unreadItemCount: Int {
    TiebaIMClient.shared.totalUnreadCount()
  }

  var hasLoadedOnce: Bool { true }

  func resolvedTrackedScrollView() -> UIScrollView? {
    tableView
  }

  func loadIfNeeded() {
    reloadLocalData()
    syncBanner()
    guard TiebaUserAPI.isLoggedIn else { return }
    if !hasTriggeredInitialSync {
      hasTriggeredInitialSync = true
      triggerSync(showErrorPill: false)
    } else {
      TiebaIMClient.shared.connectAndSyncIfNeeded()
    }
  }

  func handleBecameVisible() {
    reloadLocalData()
    syncBanner()
    guard TiebaUserAPI.isLoggedIn else { return }
    TiebaIMClient.shared.connectAndSyncIfNeeded(forceSync: true)
  }

  func refreshFromReselect() {
    tableView.setContentOffset(CGPoint(x: 0, y: -tableView.contentInset.top), animated: true)
    triggerSync(showErrorPill: true)
  }

  func markAllReadLocally() {
    lastUnreadScrollIndex = -1
    TiebaIMClient.shared.markAllConversationsRead()
    if isViewLoaded {
      reloadLocalData()
    }
  }

  @discardableResult
  func scrollToNextUnread() -> Bool {
    if isViewLoaded, conversations.isEmpty {
      reloadLocalData()
    }
    let unreadIndices = conversations.indices.filter { conversations[$0].unreadCount > 0 }
    guard !unreadIndices.isEmpty else {
      lastUnreadScrollIndex = -1
      return false
    }
    let target = unreadIndices.first(where: { $0 > lastUnreadScrollIndex }) ?? unreadIndices[0]
    lastUnreadScrollIndex = target
    guard isViewLoaded else { return true }
    let indexPath = IndexPath(row: target, section: 0)
    if target < tableView.numberOfRows(inSection: 0) {
      tableView.scrollToRow(at: indexPath, at: .top, animated: true)
    }
    return true
  }

  func screenThemeDidChange() {
    applyTheme()
  }

  // MARK: - 同步与状态

  @objc private func handlePullRefresh() {
    triggerSync(showErrorPill: true)
  }

  @objc private func handleManualSync() {
    TiebaSceneHaptics.fire("press")
    triggerSync(showErrorPill: true)
  }

  private func triggerSync(showErrorPill: Bool) {
    guard TiebaUserAPI.isLoggedIn else {
      refreshControl.endRefreshing()
      return
    }
    Task { @MainActor [weak self] in
      guard let self else { return }
      defer { self.refreshControl.endRefreshing() }
      do {
        _ = try await TiebaIMClient.shared.syncNow()
        self.reloadLocalData()
        self.syncBanner()
      } catch {
        self.syncBanner()
        if showErrorPill {
          self.pill.showResult(success: false, text: error.localizedDescription)
        }
      }
    }
  }

  private func reloadLocalData() {
    conversations = TiebaIMClient.shared.conversations()
    tableView.reloadData()

    let isEmpty = conversations.isEmpty
    stateView.isHidden = !isEmpty
    tableView.isHidden = false
    if isEmpty {
      stateView.showsSpinner = false
      stateView.imageName = "bubble.left.and.bubble.right"
      stateView.text = "暂无私信"
      stateView.secondaryText = "可在用户主页点击「私信」发起对话，或下拉同步新私信"
      stateView.buttons = [
        TiebaStateButton(raw: [
          "id": "sync",
          "title": "同步私信",
          "style": "glass",
          "icon": "arrow.clockwise",
          "capsule": true,
        ])
      ]
    }
  }

  private func syncBanner() {
    switch TiebaIMClient.shared.connectionState {
    case .connecting:
      bannerHeightConstraint?.constant = 36
      statusSpinner.startAnimating()
      statusLabel.text = "正在连接贴吧私信服务…"
      statusActionButton.isHidden = true
    case .failed(let message):
      bannerHeightConstraint?.constant = 38
      statusSpinner.stopAnimating()
      statusLabel.text = message
      statusActionButton.isHidden = false
    case .connected, .disconnected:
      bannerHeightConstraint?.constant = 0
      statusSpinner.stopAnimating()
      statusActionButton.isHidden = true
    }
    view.layoutIfNeeded()
  }
}

// MARK: - UITableViewDataSource & Delegate

extension TiebaDMListViewController: UITableViewDataSource, UITableViewDelegate {
  func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
    conversations.count
  }

  func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
    guard let cell = tableView.dequeueReusableCell(
      withIdentifier: TiebaDMConversationCell.reuseId,
      for: indexPath
    ) as? TiebaDMConversationCell else {
      return UITableViewCell()
    }
    cell.configure(with: conversations[indexPath.row])
    return cell
  }

  func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
    tableView.deselectRow(at: indexPath, animated: true)
    guard conversations.indices.contains(indexPath.row) else { return }
    let conv = conversations[indexPath.row]
    TiebaSceneHaptics.fire("press")
    TiebaNavigator.shared.navigate(
      .directMessage(
        uid: String(conv.peerUid),
        name: conv.displayName,
        portrait: conv.peerPortrait
      ),
      from: { [weak self, weak tableView] in
        guard let self, let tableView, let path = tableView.indexPathsForVisibleRows?.first(where: {
          self.conversations.indices.contains($0.row) && self.conversations[$0.row].peerUid == conv.peerUid
        }) else { return nil }
        return tableView.cellForRow(at: path)?.contentView
      }
    )
  }

  func tableView(
    _ tableView: UITableView,
    trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath
  ) -> UISwipeActionsConfiguration? {
    guard conversations.indices.contains(indexPath.row) else { return nil }
    let conv = conversations[indexPath.row]
    let deleteAction = UIContextualAction(style: .destructive, title: "删除") { _, _, done in
      TiebaIMClient.shared.deleteConversation(peerUid: conv.peerUid)
      done(true)
    }
    return UISwipeActionsConfiguration(actions: [deleteAction])
  }
}

// MARK: - 会话卡片行

private final class TiebaDMConversationCell: UITableViewCell {
  static let reuseId = "TiebaDMConversationCell"

  private let cardView = UIView()
  private let avatarView = UIImageView()
  private let avatarInitialLabel = UILabel()
  private let nameLabel = UILabel()
  private let timeLabel = UILabel()
  private let previewLabel = UILabel()
  private let badgeLabel = UILabel()

  override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
    super.init(style: style, reuseIdentifier: reuseIdentifier)
    selectionStyle = .none
    backgroundColor = .clear
    contentView.backgroundColor = .clear
    buildSubviews()
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

  override func prepareForReuse() {
    super.prepareForReuse()
    NukeExtensions.cancelRequest(for: avatarView)
    avatarView.image = nil
    avatarInitialLabel.isHidden = false
  }

  private func buildSubviews() {
    cardView.translatesAutoresizingMaskIntoConstraints = false
    cardView.layer.cornerRadius = 18
    cardView.layer.cornerCurve = .continuous
    contentView.addSubview(cardView)

    avatarView.translatesAutoresizingMaskIntoConstraints = false
    avatarView.contentMode = .scaleAspectFill
    avatarView.clipsToBounds = true
    avatarView.layer.cornerRadius = 23
    cardView.addSubview(avatarView)

    avatarInitialLabel.translatesAutoresizingMaskIntoConstraints = false
    avatarInitialLabel.font = .systemFont(ofSize: 17, weight: .semibold)
    avatarInitialLabel.textAlignment = .center
    avatarView.addSubview(avatarInitialLabel)

    nameLabel.translatesAutoresizingMaskIntoConstraints = false
    nameLabel.font = .systemFont(ofSize: 16, weight: .semibold)
    nameLabel.numberOfLines = 1
    nameLabel.lineBreakMode = .byTruncatingTail
    nameLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    cardView.addSubview(nameLabel)

    timeLabel.translatesAutoresizingMaskIntoConstraints = false
    timeLabel.font = .systemFont(ofSize: 12, weight: .regular)
    timeLabel.setContentHuggingPriority(.required, for: .horizontal)
    timeLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
    cardView.addSubview(timeLabel)

    previewLabel.translatesAutoresizingMaskIntoConstraints = false
    previewLabel.font = .systemFont(ofSize: 14, weight: .regular)
    previewLabel.numberOfLines = 1
    previewLabel.lineBreakMode = .byTruncatingTail
    previewLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    cardView.addSubview(previewLabel)

    badgeLabel.translatesAutoresizingMaskIntoConstraints = false
    badgeLabel.font = .monospacedDigitSystemFont(ofSize: 11, weight: .bold)
    badgeLabel.textColor = .white
    badgeLabel.textAlignment = .center
    badgeLabel.layer.cornerRadius = 9.5
    badgeLabel.clipsToBounds = true
    badgeLabel.setContentHuggingPriority(.required, for: .horizontal)
    cardView.addSubview(badgeLabel)

    NSLayoutConstraint.activate([
      cardView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 4),
      cardView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -4),
      cardView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
      cardView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),

      avatarView.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 12),
      avatarView.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 12),
      avatarView.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -12),
      avatarView.widthAnchor.constraint(equalToConstant: 46),
      avatarView.heightAnchor.constraint(equalToConstant: 46),

      avatarInitialLabel.centerXAnchor.constraint(equalTo: avatarView.centerXAnchor),
      avatarInitialLabel.centerYAnchor.constraint(equalTo: avatarView.centerYAnchor),

      nameLabel.topAnchor.constraint(equalTo: avatarView.topAnchor, constant: 2),
      nameLabel.leadingAnchor.constraint(equalTo: avatarView.trailingAnchor, constant: 12),
      nameLabel.trailingAnchor.constraint(lessThanOrEqualTo: timeLabel.leadingAnchor, constant: -8),

      timeLabel.centerYAnchor.constraint(equalTo: nameLabel.centerYAnchor),
      timeLabel.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -14),

      previewLabel.bottomAnchor.constraint(equalTo: avatarView.bottomAnchor, constant: -2),
      previewLabel.leadingAnchor.constraint(equalTo: nameLabel.leadingAnchor),
      previewLabel.trailingAnchor.constraint(lessThanOrEqualTo: badgeLabel.leadingAnchor, constant: -8),

      badgeLabel.centerYAnchor.constraint(equalTo: previewLabel.centerYAnchor),
      badgeLabel.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -14),
      badgeLabel.heightAnchor.constraint(equalToConstant: 19),
      badgeLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: 19),
    ])
  }

  func configure(with conv: TiebaDMConversation) {
    let theme = TiebaChromeTheme.current
    cardView.backgroundColor = theme.dark
      ? UIColor(white: 1, alpha: 0.07)
      : UIColor.secondarySystemGroupedBackground
    avatarView.backgroundColor = theme.tint.withAlphaComponent(0.15)
    avatarInitialLabel.textColor = theme.tint
    nameLabel.textColor = .label
    timeLabel.textColor = .tertiaryLabel
    previewLabel.textColor = .secondaryLabel
    badgeLabel.backgroundColor = .systemRed

    let title = conv.displayName
    nameLabel.text = title
    avatarInitialLabel.text = String(title.prefix(1))
    previewLabel.text = conv.lastPreview.isEmpty ? "开始聊天" : conv.lastPreview
    timeLabel.text = Self.formatTime(conv.lastTime)

    if conv.unreadCount > 0 {
      badgeLabel.isHidden = false
      let text = conv.unreadCount > 99 ? "99+" : "\(conv.unreadCount)"
      badgeLabel.text = "  \(text)  "
    } else {
      badgeLabel.isHidden = true
      badgeLabel.text = nil
    }

    NukeExtensions.cancelRequest(for: avatarView)
    avatarView.image = nil
    avatarInitialLabel.isHidden = false
    if let url = TiebaSimpleRowParser.avatarURL(conv.peerPortrait) {
      let options = TiebaNuke.options(maxPixel: 138, mode: .fill, transition: false)
      loadImage(with: TiebaNuke.secureURL(url), options: options, into: avatarView) { [weak self] result in
        if case .success = result {
          self?.avatarInitialLabel.isHidden = true
        }
      }
    }
  }

  private static func formatTime(_ seconds: Int64) -> String {
    guard seconds > 0 else { return "" }
    let date = Date(timeIntervalSince1970: TimeInterval(seconds))
    let diff = Date().timeIntervalSince(date)
    if diff < 60 { return "刚刚" }
    let cal = Calendar.current
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "zh_CN")
    if cal.isDateInToday(date) {
      formatter.dateFormat = "HH:mm"
      return formatter.string(from: date)
    }
    if cal.isDateInYesterday(date) {
      return "昨天"
    }
    if cal.component(.year, from: date) == cal.component(.year, from: Date()) {
      formatter.dateFormat = "MM-dd"
      return formatter.string(from: date)
    }
    formatter.dateFormat = "yy/MM/dd"
    return formatter.string(from: date)
  }
}
