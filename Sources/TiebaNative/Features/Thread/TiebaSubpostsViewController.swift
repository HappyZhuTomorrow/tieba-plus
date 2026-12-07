// 楼中楼面板：层主和子回复使用同一个列表，索引与当前显示的行一致。
import UIKit

final class TiebaSubpostsViewController: TiebaPostListPageController, TiebaNativeScreen {
  var screenTitle: String? {
    displayFloor.isEmpty ? "楼中楼" : "第\(displayFloor)楼"
  }
  var screenRightBarItems: [UIBarButtonItem]? { openThreadBarItem() }

  private let threadId: String
  private var postId: String
  private var forumId: String
  private var threadAuthorId: String
  private var forumName: String
  private let threadTitle: String
  private let focusID: String?
  private var didAppearForFocus = false
  private var needsInitialFocus: Bool
  private var pendingOpenThread = false

  /// 父楼（pbFloor 的 floorPost；旧页 parentPostCache 的权威替代）。
  private var floorPost: TiebaThreadPost?
  private var subPosts: [TiebaThreadPost] = []
  private var displayFloor = ""

  private let replyBar = TiebaSubpostReplyBar()

  override var reachEndThreshold: CGFloat { 0.5 }
  override var pillBottomInset: CGFloat { 76 }
  override var emptySecondaryText: String { "成为第一个加入这场对话的人" }

  /// 类型化入口：floor = nil 表示楼层未知（显示「第?楼」，首包后由 floorPost.floor 补）。
  init(
    threadId: String,
    postId: String,
    forumId: String,
    floor: Int?,
    threadAuthorId: String,
    forumName: String,
    threadTitle: String,
    focusID: String? = nil
  ) {
    self.threadId = threadId
    self.postId = postId
    self.forumId = forumId
    self.displayFloor = floor.map(String.init) ?? ""
    self.threadAuthorId = threadAuthorId
    self.forumName = forumName
    self.threadTitle = threadTitle
    let validID = focusID.flatMap { (Int64($0) ?? 0) > 0 ? $0 : nil }
    self.focusID = validID
    self.needsInitialFocus = validID != nil
    super.init(nibName: nil, bundle: nil)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

  func screenThemeDidChange() {
    applyPalette()
    replyBar.configure(
      placeholder: displayFloor.isEmpty ? "回复这一楼…" : "回复第\(displayFloor)楼…",
      palette: list.palette.base
    )
    // 宽度闸门与"宽度未就位就暂存"都归 driver，这里只判"已经发布过一页"。
    if pageKey.isEmpty == false {
      publish(fresh: false)
    }
  }

  override func applyPalette() {
    super.applyPalette()
    view.backgroundColor = .systemBackground
    list.backgroundColor = .clear
  }

  // MARK: - 生命周期

  override func viewDidLoad() {
    super.viewDidLoad()
    applyPalette()
    installSharedSubviews()
    configureSharedList()
    // conversation 行自带克制 hairline；关闭 list 的卡片档行距缝隙，避免双分隔。
    list.separatorHeight = 0
    // 顶栏下的遮罩只覆盖安全区；正文区域的触摸由列表接收。
    let topBackdrop = UIView()
    topBackdrop.backgroundColor = .systemBackground
    topBackdrop.isUserInteractionEnabled = false
    topBackdrop.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(topBackdrop)
    NSLayoutConstraint.activate([
      topBackdrop.topAnchor.constraint(equalTo: view.topAnchor),
      topBackdrop.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      topBackdrop.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      topBackdrop.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
    ])
    replyBar.translatesAutoresizingMaskIntoConstraints = false
    replyBar.onTap = { [weak self] in self?.openReplyComposer(replySubPost: nil) }
    replyBar.configure(
      placeholder: displayFloor.isEmpty ? "回复这一楼…" : "回复第\(displayFloor)楼…",
      palette: list.palette.base
    )
    view.addSubview(replyBar)
    NSLayoutConstraint.activate([
      replyBar.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
      replyBar.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
      replyBar.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -8),
      replyBar.heightAnchor.constraint(equalToConstant: 46),
    ])
    view.bringSubviewToFront(pill)
    reload()
  }

  /// 列表自带 refreshControl 且 contentInsetAdjustmentBehavior = .never：顶部内白自补。
  override func applyInsets() {
    applyBaseInsets()
    list.contentInsetBottom = view.safeAreaInsets.bottom + 72
  }

  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    didAppearForFocus = true
    view.layoutIfNeeded()
    focusReplyIfReady()
    openThreadIfReady()
  }

  override func viewWillDisappear(_ animated: Bool) {
    super.viewWillDisappear(animated)
    didAppearForFocus = false
    pendingOpenThread = false
  }

  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()
    focusReplyIfReady()
  }

  // MARK: - 数据

  override func reload() {
    guard !isLoading else {
      list.endRefreshing()
      return
    }
    guard !threadId.isEmpty, !postId.isEmpty || focusID != nil else {
      list.endRefreshing()
      showState(.error("缺少帖子或楼层 ID"))
      return
    }
    isLoading = true
    loadGeneration += 1
    let generation = loadGeneration
    if rowPosts.isEmpty {
      showState(.loading)
    }
    let target = needsInitialFocus || postId.isEmpty ? focusID : nil
    Task { @MainActor in
      defer {
        self.isLoading = false
        self.isUserRefresh = false
        self.list.endRefreshing()
        self.openThreadIfReady()
      }
      do {
        let page: TiebaThreadFloorPage
        // spid 让服务端直接返回目标回复所在页。回复已删除或定位请求失败时仍可阅读整楼。
        if self.postId.isEmpty {
          page = try await TiebaThreadAPI.floor(
            threadId: self.threadId, postId: "", forumId: self.forumId, page: 1, focusID: target)
        } else if let target, let located = try? await TiebaThreadAPI.floor(
          threadId: self.threadId, postId: self.postId, forumId: self.forumId, page: 1, focusID: target
        ), located.subPosts.contains(where: { $0.id == target }) {
          page = located
        } else {
          page = try await TiebaThreadAPI.floor(
            threadId: self.threadId, postId: self.postId, forumId: self.forumId, page: 1
          )
        }
        if let target, generation == self.loadGeneration, !page.subPosts.contains(where: { $0.id == target }) {
          self.needsInitialFocus = false
          self.pill.showResult(success: false, text: "这条回复暂时无法定位")
        }
        self.apply(page, replacing: true, generation: generation)
        if generation == self.loadGeneration, self.isUserRefresh {
          TiebaSceneHaptics.fire("toggle")
        }
      } catch {
        guard generation == self.loadGeneration else { return }
        if self.rowPosts.isEmpty {
          self.showState(.error(error.localizedDescription))
        } else {
          self.pill.showResult(success: false, text: "加载失败")
        }
      }
    }
  }

  override func loadMore() {
    guard hasMore, !isLoading, !isLoadingMore, currentPage > 0 else { return }
    isLoadingMore = true
    list.footerState = .loading
    let generation = loadGeneration
    Task { @MainActor in
      defer {
        self.isLoadingMore = false
        // 代际不符 = 期间已整页替换：footer 交给新代际的 apply。
        if generation == self.loadGeneration {
          self.updateFooter()
        }
      }
      do {
        let page = try await TiebaThreadAPI.floor(
          threadId: self.threadId,
          postId: self.postId,
          forumId: self.forumId,
          page: self.currentPage + 1
        )
        guard generation == self.loadGeneration else { return }
        self.apply(page, replacing: false, generation: generation)
      } catch {
        guard generation == self.loadGeneration else { return }
        self.pill.showResult(success: false, text: "加载失败")
      }
    }
  }

  private func apply(_ page: TiebaThreadFloorPage, replacing: Bool, generation: Int) {
    guard generation == loadGeneration else { return }
    if replacing {
      floorPost = page.floorPost
      if let id = floorPost?.id, (Int64(id) ?? 0) > 0 { postId = id }
      if forumId.isEmpty { forumId = page.forumId }
      if forumName.isEmpty { forumName = page.forumName }
      if threadAuthorId.isEmpty { threadAuthorId = page.threadAuthorId }
      subPosts = page.subPosts
      if displayFloor.isEmpty, let floor = page.floorPost?.floor, floor > 0 {
        displayFloor = String(floor)
        if let host = parent as? TiebaRouteHostViewController { host.syncNativeScreenChrome() }
      }
    } else {
      // 服务端每页会回吐楼层本体：仅在本页缺父楼时补上（按 id 去重回复）。
      if floorPost == nil { floorPost = page.floorPost }
      let existing = Set(subPosts.map(\.id))
      subPosts.append(contentsOf: page.subPosts.filter { existing.contains($0.id) == false })
    }
    currentPage = page.current
    hasMore = page.hasMore
    publish(fresh: replacing)
  }

  override var driverKeyPrefix: String { "subposts-\(threadId)-\(postId)" }

  /// 后台测量结果盒：prepare 在 detached 上写、land 在主线程读，同一 Task 内顺序 await。
  private final class PreparedSubpostsPage: @unchecked Sendable {
    var models: [TiebaPostRowModel] = []
    var posts: [TiebaThreadPost] = []
    var identities: [TiebaRowDiff.Entry.Identity] = []
  }

  /// 第 0 行有层主时按 context 样式排版，后续子回复沿用 reply 样式。
  ///
  /// 页键 / 宽度闸门 / 发布序号 / 回主守卫归 `TiebaRowPageDriver.publishPrepared`。
  override func publish(fresh: Bool) {
    let parentID = floorPost?.id
    let source = (floorPost.map { [$0] } ?? []) + subPosts
    // 纯追加判据同帖子页：新行以已发布行为前缀（只比 id）⇒ 不换页键 ⇒ 不整页 reload。
    let previousIds = rowPosts.map(\.id)
    let preferences = TiebaPostPreferences.load()
    let previousPreferences = TiebaPostRowMetrics.shared.row(pageKey: pageKey, index: 0)?.preferences
    let appendOnly =
      !previousIds.isEmpty
      && previousPreferences?.imagesStacked == preferences.imagesStacked
      && previousPreferences?.imagesGrid == preferences.imagesGrid
      && source.count >= previousIds.count
      && zip(source, previousIds).allSatisfy { $0.id == $1 }
    let selectedID = focusID
    let authorId = threadAuthorId
    let forum = forumName
    let blockFilter = TiebaPostBlockFilter.load()
    let palette = list.palette.base
    let accountUid = TiebaBackgroundSnapshot.shared.uid
    let hideBlocked = TiebaPreferenceSnapshot.bool("hideBlockedContent", default: false)
    let shouldStickToTop = !needsInitialFocus && (list.isHidden || list.isAtTop)
    let box = PreparedSubpostsPage()
    driver.publishPrepared(fresh: fresh, appendOnly: appendOnly) { key, width in
      var models: [TiebaPostRowModel] = []
      var kept: [TiebaThreadPost] = []
      var identities: [TiebaRowDiff.Entry.Identity] = []
      for (index, post) in source.enumerated() {
        let isParent = index == 0 && post.id == parentID
        if !isParent && hideBlocked {
          if blockFilter.isUserBlocked(uid: post.authorId, name: post.authorName) { continue }
          if blockFilter.isContentBlocked(post.plainText) { continue }
        }
        models.append(TiebaPostRowModel(
          pageKey: key,
          index: models.count,
          post: post,
          isMain: isParent,
          canDelete: !isParent && accountUid.isEmpty == false && post.authorId == accountUid,
          threadAuthorId: authorId,
          toolbar: nil,
          preferences: preferences,
          blockFilter: blockFilter,
          palette: palette,
          forumName: forum,
          containerWidth: width,
          isFocusedReply: !isParent && post.id == selectedID
        ))
        kept.append(post)
        identities.append(TiebaPostRowIdentity.make(post))
      }
      box.models = models
      box.posts = kept
      box.identities = identities
    } land: { [weak self] key in
      guard let self else { return }
      let hadChildren = self.rowPosts.count > 1
      self.rowPosts = box.posts
      TiebaPostRowMetrics.shared.prepare(pageKey: key, models: box.models)
      TiebaKindRowPages.shared.publish(
        pageKey: key, kinds: Array(repeating: .post, count: box.models.count)
      )
      self.list.setPage(pageKey: key, identities: box.identities)
      if hadChildren != (box.posts.count > 1), box.models.first?.isMain == true {
        self.list.refreshPostRow(index: 0)
      }
      if box.models.isEmpty {
        self.showState(.empty)
      } else {
        self.updateFooter()
        self.showList()
      }
      self.applyInsets()
      if !self.focusReplyIfReady(), shouldStickToTop {
        self.list.scrollToTop(animated: false)
      }
      self.view.setNeedsLayout()
      self.refreshMediaVisibility()
    }
  }

  /// 只在初次进入时移动视口，点赞、分页、切换主题都保留用户的阅读位置。
  @discardableResult private func focusReplyIfReady() -> Bool {
    guard didAppearForFocus, needsInitialFocus, let focusID, !list.isHidden, list.window != nil,
          let index = rowPosts.firstIndex(where: { $0.id == focusID }) else { return false }
    let centerY = (view.safeAreaInsets.top + list.bounds.height - view.safeAreaInsets.bottom - 72) / 2
    guard centerY > 0 else { return false }
    needsInitialFocus = false
    let centered = list.centerItem(at: index, viewportMidY: centerY, animated: !UIAccessibility.isReduceMotionEnabled)
    needsInitialFocus = !centered
    return centered
  }

  // MARK: - 列表事件

  private func updateFooter() {
    if hasMore {
      list.footerState = .more
    } else {
      list.footerState = rowPosts.count == 1 && rowPosts.first?.id == floorPost?.id ? .emptyConversation : .none
    }
  }

  override func handleListEvent(_ event: TiebaKindListEvent) {
    if case .footerTap = event, list.footerState == .emptyConversation {
      reload()
    } else {
      super.handleListEvent(event)
    }
  }

  override func handlePostEvent(_ index: Int, _ event: TiebaPostRowEvent) {
    guard rowPosts.indices.contains(index) else { return }
    let post = rowPosts[index]
    let isParent = index == 0 && post.id == floorPost?.id
    switch event {
    case .avatar:
      guard post.authorId.isEmpty == false else { return }
      TiebaNavigator.shared.navigate(.user(uid: post.authorId))
    case .agree:
      toggleAgree(post, objType: isParent ? 1 : 2)
    case .copyContent:
      copyContent(post)
    case .copyTitle:
      copyTitle()
    case .share:
      share(post: post)
    case .copyLink:
      TiebaClipboard.setString(threadURL(postId: post.id))
      TiebaSceneHaptics.fire("action-success")
      pill.showResult(success: true, text: "已复制")
    case .reply:
      openReplyComposer(replySubPost: isParent ? nil : post)
    case .delete:
      if !isParent { confirmDeleteSubPost(post) }
    case .subPosts, .votePoll:
      break
    case .image(let mediaIndex, let rect):
      openImageBrowser(post: post, index: mediaIndex, rect: rect)
    case .link(let url):
      TiebaLinkOpener.open(url)
    case .user(let uid):
      guard uid.isEmpty == false else { return }
      TiebaNavigator.shared.navigate(.user(uid: uid))
    case .toggleSeeLz, .selectSort:
      break
    }
  }

  private func copyContent(_ post: TiebaThreadPost) {
    TiebaSceneHaptics.fire("press")
    TiebaClipboard.setString(post.plainText.isEmpty ? "[图片/视频/音频]" : post.plainText)
    TiebaSceneHaptics.fire("action-success")
    pill.showResult(success: true, text: "已复制")
  }

  /// 本页没有标题块（父楼是 context 角色、不画标题），标题取自进页时带的 threadTitle。
  private func copyTitle() {
    let title = threadTitle.trimmingCharacters(in: .whitespacesAndNewlines)
    guard title.isEmpty == false else { return }
    TiebaClipboard.setString(title)
    TiebaSceneHaptics.fire("action-success")
    pill.showResult(success: true, text: "已复制标题")
  }

  // MARK: - 动作

  /// 单行重发（点赞用）：只重建这一行的模型并替换页内那一条，**不整页 publish**。
  /// 改前点赞走 publish(fresh: false)：整页行会被重新测量一遍（几十行 TextKit），
  /// 而这次改动只有红心与计数两个字段。与帖子页 republishRow 同一通道。
  private func refreshRow(postId: String) {
    guard let index = rowPosts.firstIndex(where: { $0.id == postId }),
          let current = TiebaPostRowMetrics.shared.row(pageKey: pageKey, index: index),
          let updated = currentPost(id: postId) else { return }
    let key = pageKey
    Task { @MainActor in
      let model = await Task.detached(priority: .userInitiated) {
        TiebaPostRowModel(replacing: current, post: updated)
      }.value
      guard self.pageKey == key, self.rowPosts.indices.contains(index), self.rowPosts[index].id == postId,
            self.currentPost(id: postId)?.isAgree == updated.isAgree else { return }
      self.rowPosts[index] = updated
      TiebaPostRowMetrics.shared.replace(pageKey: key, index: index, model: model)
      self.list.setPage(pageKey: key, identities: self.rowPosts.map { TiebaPostRowIdentity.make($0) })
    }
  }

  private func currentPost(id: String) -> TiebaThreadPost? {
    if let child = subPosts.first(where: { $0.id == id }) { return child }
    if let parent = floorPost, parent.id == id { return parent }
    return nil
  }

  /// 点赞和失败回滚都只更新对应的行。
  private func toggleAgree(_ post: TiebaThreadPost, objType: Int) {
    guard requireLogin(), runOnce("agree:\(post.id)") else { return }
    let next = post.isAgree == false
    patchPost(post.id) {
      $0.isAgree = next
      $0.agreeNum = max(0, $0.agreeNum + (next ? 1 : -1))
    }
    refreshRow(postId: post.id)
    Task { @MainActor in
      defer { finishOnce("agree:\(post.id)") }
      do {
        try await TiebaThreadActionAPI.setAgree(
          threadId: threadId,
          postId: post.id,
          agree: next,
          objType: objType
        )
        TiebaSceneHaptics.fire("action-success")
        pill.showResult(success: true, text: next ? "点赞成功" : "已取消点赞")
      } catch {
        if let current = self.currentPost(id: post.id), current.isAgree == next {
          self.patchPost(post.id) {
            $0.isAgree = next == false
            $0.agreeNum = max(0, $0.agreeNum + (next ? -1 : 1))
          }
          self.refreshRow(postId: post.id)
        }
        TiebaSceneHaptics.fire("action-fail")
        pill.showResult(success: false, text: "点赞失败，请稍后重试")
      }
    }
  }

  private func patchPost(_ postId: String, _ patch: (inout TiebaThreadPost) -> Void) {
    if let index = subPosts.firstIndex(where: { $0.id == postId }) {
      patch(&subPosts[index])
    } else if var parent = floorPost, parent.id == postId {
      patch(&parent)
      floorPost = parent
    }
  }

  private func share(post: TiebaThreadPost) {
    TiebaSceneHaptics.fire("press")
    let url = threadURL(postId: post.id)
    // 分享文案 = 标题 + 吧名 + 链接（与帖子页同一口径）。
    var lines: [String] = []
    let title = threadTitle.trimmingCharacters(in: .whitespacesAndNewlines)
    if title.isEmpty == false { lines.append(title) }
    let forum = forumName.trimmingCharacters(in: .whitespacesAndNewlines)
    if forum.isEmpty == false { lines.append("\(forum)吧") }
    lines.append(url)
    TiebaShareSheet.present(text: lines.joined(separator: "\n"), from: presenterViewController)
  }

  private func threadURL(postId: String) -> String {
    postId.isEmpty
      ? "https://tieba.baidu.com/p/\(threadId)"
      : "https://tieba.baidu.com/p/\(threadId)?pid=\(postId)"
  }

  private func openImageBrowser(post: TiebaThreadPost, index: Int, rect: CGRect) {
    presentImageBrowser(
      post: post,
      index: index,
      rect: rect,
      contextTitle: post.id == floorPost?.id && !threadTitle.isEmpty ? threadTitle : Self.floorSummary(post)
    )
  }

  @objc private func openThread() {
    guard !threadId.isEmpty else { return }
    TiebaSceneHaptics.fire("press")
    pendingOpenThread = true
    openThreadIfReady()
  }

  private func openThreadIfReady() {
    guard pendingOpenThread, didAppearForFocus else { return }
    // 从消息进来时只有子回复 spid，首包才给出它所在的父楼 pid。
    guard (Int64(postId) ?? 0) > 0 else {
      if !isLoading {
        pendingOpenThread = false
        pill.showResult(success: false, text: "暂时无法定位这一楼，请下拉重试")
      }
      return
    }
    pendingOpenThread = false
    let open = { [threadId, postId] in
      TiebaNavigator.shared.openThreadFromSubposts(threadId: threadId, postId: postId)
    }
    if let panel = navigationController as? TiebaSubpostsPanel {
      panel.dismiss(animated: true, completion: open)
    } else {
      open()
    }
  }

  // MARK: - 顶栏

  private func openThreadBarItem() -> [UIBarButtonItem]? {
    guard !threadId.isEmpty else { return nil }
    let item = UIBarButtonItem(
      image: UIImage(systemName: "doc.text"),
      style: .plain,
      target: self,
      action: #selector(openThread)
    )
    item.accessibilityLabel = "打开原帖"
    item.accessibilityHint = "在原帖中定位到这一楼"
    item.tintColor = TiebaChromeTheme.current.navTint
    return [item]
  }

  // MARK: - 楼中楼回复 / 删除

  private func openReplyComposer(replySubPost: TiebaThreadPost?) {
    guard requireLogin() else { return }
    let floorNum = Int(displayFloor) ?? floorPost?.floor
    let composer = TiebaReplyComposerViewController(
      target: .floor(
        forumId: forumId,
        forumName: forumName,
        threadId: threadId,
        quotePostId: postId,
        floorNumber: floorNum,
        replySubPostId: replySubPost?.id,
        replyUserName: replySubPost?.displayName
      )
    ) { [weak self] _ in
      guard let self else { return }
      self.pill.showResult(success: true, text: "回复成功")
      self.reload()
    }
    presenterViewController.present(composer, animated: true)
  }

  private func confirmDeleteSubPost(_ post: TiebaThreadPost) {
    guard requireLogin() else { return }
    let alert = UIAlertController(
      title: "删除回复",
      message: "确定要删除这条楼中楼回复吗？删除后无法恢复。",
      preferredStyle: .alert
    )
    alert.addAction(UIAlertAction(title: "取消", style: .cancel))
    alert.addAction(UIAlertAction(title: "删除", style: .destructive) { [weak self] _ in
      self?.performDeleteSubPost(post)
    })
    presenterViewController.present(alert, animated: true)
  }

  private func performDeleteSubPost(_ post: TiebaThreadPost) {
    let key = "deleteSub:\(post.id)"
    guard runOnce(key) else { return }
    pill.show(text: "正在删除…", progress: nil)
    Task { @MainActor in
      defer { finishOnce(key) }
      do {
        try await TiebaThreadActionAPI.deleteReply(
          threadId: threadId,
          forumId: forumId,
          forumName: forumName,
          postId: post.id
        )
        subPosts.removeAll { $0.id == post.id }
        publish(fresh: false)
        TiebaSceneHaptics.fire("action-success")
        pill.showResult(success: true, text: "已删除回复")
      } catch {
        TiebaSceneHaptics.fire("action-fail")
        let detail = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        pill.showResult(success: false, text: detail.isEmpty ? "删除失败" : detail)
      }
    }
  }
}

private final class TiebaSubpostReplyBar: UIControl {
  var onTap: (() -> Void)?

  private let glass = TiebaGlassContainerView.makeEffect(clear: true)
  private let background = UIView()
  private let iconView = UIImageView()
  private let label = UILabel()

  override init(frame: CGRect) {
    super.init(frame: frame)
    clipsToBounds = false
    layer.cornerRadius = 23
    layer.cornerCurve = .continuous
    layer.shadowColor = UIColor.black.cgColor
    layer.shadowOpacity = 0.12
    layer.shadowRadius = 14
    layer.shadowOffset = CGSize(width: 0, height: 6)

    glass.isUserInteractionEnabled = false
    glass.clipsToBounds = true
    glass.layer.cornerRadius = 23
    glass.layer.cornerCurve = .continuous
    addSubview(glass)

    background.isUserInteractionEnabled = false
    background.clipsToBounds = true
    background.layer.cornerRadius = 23
    background.layer.cornerCurve = .continuous
    addSubview(background)

    iconView.image = UIImage(
      systemName: "square.and.pencil",
      withConfiguration: UIImage.SymbolConfiguration(pointSize: 16, weight: .medium)
    )
    iconView.contentMode = .scaleAspectFit
    iconView.isUserInteractionEnabled = false
    addSubview(iconView)

    label.font = .systemFont(ofSize: 15, weight: .regular)
    label.isUserInteractionEnabled = false
    addSubview(label)

    addTarget(self, action: #selector(handleTap), for: .touchUpInside)
    isAccessibilityElement = true
    accessibilityTraits = .button
    accessibilityLabel = "发表楼中楼回复"
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

  func configure(placeholder: String, palette: TiebaFeedRowPalette) {
    let dark = palette.isNight || traitCollection.userInterfaceStyle == .dark
    glass.overrideUserInterfaceStyle = dark ? .dark : .light
    background.backgroundColor = palette.card.withAlphaComponent(dark ? 0.30 : 0.18)
    layer.shadowOpacity = dark ? 0.30 : 0.12
    iconView.tintColor = palette.primary
    label.text = placeholder
    label.textColor = TiebaAccessibleColors.metadata
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    glass.frame = bounds
    background.frame = bounds
    layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: layer.cornerRadius).cgPath
    iconView.frame = CGRect(x: 16, y: (bounds.height - 18) / 2, width: 18, height: 18)
    label.frame = CGRect(x: 42, y: 0, width: max(bounds.width - 58, 0), height: bounds.height)
  }

  @objc private func handleTap() {
    TiebaSceneHaptics.fire("press")
    onTap?()
  }
}
