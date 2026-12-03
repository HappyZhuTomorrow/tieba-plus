// 回复主贴 / 回复楼层 / 回复楼中楼的原生底部编辑器（支持配图上传、贴吧表情、
// 草稿自动保存以及百度风控验证码弹窗承接）。
import Nuke
import NukeExtensions
import PhotosUI
import UIKit
import WebKit

enum TiebaReplyComposerTarget: Sendable {
  case thread(forumId: String, forumName: String, threadId: String, threadTitle: String)
  case floor(
    forumId: String,
    forumName: String,
    threadId: String,
    quotePostId: String,
    floorNumber: Int?,
    replySubPostId: String?,
    replyUserName: String?
  )

  var forumId: String {
    switch self {
    case .thread(let fid, _, _, _), .floor(let fid, _, _, _, _, _, _): return fid
    }
  }

  var forumName: String {
    switch self {
    case .thread(_, let name, _, _), .floor(_, let name, _, _, _, _, _): return name
    }
  }

  var threadId: String {
    switch self {
    case .thread(_, _, let tid, _), .floor(_, _, let tid, _, _, _, _): return tid
    }
  }

  var maxImageCount: Int {
    switch self {
    case .thread: return 9
    case .floor: return 1
    }
  }

  var headerTitle: String {
    switch self {
    case .thread:
      return "回复主贴"
    case .floor(_, _, _, _, let floor, _, let userName):
      if let userName, !userName.isEmpty { return "回复 \(userName)" }
      if let floor, floor > 0 { return "回复第 \(floor) 楼" }
      return "回复楼层"
    }
  }

  var placeholderText: String {
    switch self {
    case .thread(_, _, _, let title):
      return title.isEmpty ? "写下你的回复…" : "回复：\(title)"
    case .floor(_, _, _, _, let floor, _, let userName):
      if let userName, !userName.isEmpty { return "回复 @\(userName)…" }
      if let floor, floor > 0 { return "回复第 \(floor) 楼…" }
      return "写下你的回复…"
    }
  }

  var draftKey: String {
    switch self {
    case .thread(_, _, let tid, _):
      return "@tiebalite:draft_reply_\(tid)"
    case .floor(_, _, let tid, let quoteId, _, let subId, _):
      return "@tiebalite:draft_reply_\(tid)_\(quoteId)_\(subId ?? "")"
    }
  }
}

final class TiebaReplyComposerViewController: UIViewController, UITextViewDelegate {
  private let target: TiebaReplyComposerTarget
  private let onSubmitted: (TiebaThreadActionAPI.ReplyResult) -> Void

  private let card = UIView()
  private let sendButton = UIButton(type: .system)
  private let spinner = UIActivityIndicatorView(style: .medium)
  private let textView = UITextView()
  private let placeholderLabel = UILabel()
  private var textHeight: NSLayoutConstraint?
  private let statusLabel = UILabel()
  private let attachmentStrip = TiebaComposerAttachmentStripView()
  private let emoticonStrip = TiebaComposerEmoticonStripView()
  private let photoButton = UIButton(type: .system)
  private let emoticonButton = UIButton(type: .system)
  private let countLabel = UILabel()
  private var photoPanel: TiebaReplyPhotoPanel?
  private var selectedImageUris: [String] = []
  private var isImportingPhotos = false
  private var isSubmitting = false
  private var didSubmit = false

  init(
    target: TiebaReplyComposerTarget,
    onSubmitted: @escaping (TiebaThreadActionAPI.ReplyResult) -> Void
  ) {
    self.target = target
    self.onSubmitted = onSubmitted
    super.init(nibName: nil, bundle: nil)
    modalPresentationStyle = .overFullScreen
    modalTransitionStyle = .crossDissolve
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

  override func viewDidLoad() {
    super.viewDidLoad()
    buildUI()
    restoreDraft()
    updateSendState()
  }

  override func viewIsAppearing(_ animated: Bool) {
    super.viewIsAppearing(animated)
    // 此时输入框已进窗口，键盘可与编辑器一起进场。
    if photoPanel == nil { textView.becomeFirstResponder() }
  }

  override func viewWillDisappear(_ animated: Bool) {
    super.viewWillDisappear(animated)
    if !didSubmit { saveDraftIfNeeded() }
  }

  // MARK: - UI

  private func buildUI() {
    let tint = TiebaChromeTheme.current.tint
    view.backgroundColor = .clear

    let backdrop = UIControl()
    backdrop.backgroundColor = UIColor.black.withAlphaComponent(0.16)
    backdrop.addTarget(self, action: #selector(handleBackdrop), for: .touchUpInside)
    backdrop.isAccessibilityElement = false
    backdrop.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(backdrop)

    card.translatesAutoresizingMaskIntoConstraints = false
    card.backgroundColor = .secondarySystemGroupedBackground
    card.layer.cornerRadius = 22
    card.layer.cornerCurve = .continuous
    card.clipsToBounds = true
    view.addSubview(card)

    let title = UILabel()
    title.text = target.headerTitle
    title.font = .preferredFont(forTextStyle: .footnote)
    title.adjustsFontForContentSizeCategory = true
    title.textColor = .secondaryLabel
    title.lineBreakMode = .byTruncatingTail
    let cancel = UIButton(type: .system)
    configureIcon(cancel, symbol: "xmark", label: "取消回复", action: #selector(handleCancel))
    cancel.tintColor = .secondaryLabel
    let header = UIStackView(arrangedSubviews: [title, cancel])
    header.alignment = .center
    header.isLayoutMarginsRelativeArrangement = true
    header.directionalLayoutMargins = .init(top: 0, leading: 16, bottom: 0, trailing: 2)

    textView.font = .preferredFont(forTextStyle: .body)
    textView.adjustsFontForContentSizeCategory = true
    textView.textColor = .label
    textView.backgroundColor = .clear
    textView.textContainerInset = UIEdgeInsets(top: 4, left: 11, bottom: 4, right: 11)
    textView.accessibilityLabel = "回复内容"
    textView.delegate = self

    placeholderLabel.text = target.placeholderText
    placeholderLabel.font = textView.font
    placeholderLabel.adjustsFontForContentSizeCategory = true
    placeholderLabel.textColor = .placeholderText
    placeholderLabel.lineBreakMode = .byTruncatingTail
    placeholderLabel.isAccessibilityElement = false
    placeholderLabel.translatesAutoresizingMaskIntoConstraints = false
    textView.addSubview(placeholderLabel)

    attachmentStrip.isHidden = true
    attachmentStrip.onRemove = { [weak self] index in
      guard let self, self.selectedImageUris.indices.contains(index) else { return }
      self.selectedImageUris.remove(at: index)
      self.syncAttachments()
      self.updateSendState()
    }
    emoticonStrip.isHidden = true
    emoticonStrip.onSelect = { [weak self] in self?.insertEmoticon(name: $0) }
    statusLabel.isHidden = true
    statusLabel.font = .preferredFont(forTextStyle: .caption1)
    statusLabel.textColor = .secondaryLabel
    statusLabel.textAlignment = .center

    configureIcon(photoButton, symbol: "photo.on.rectangle", label: "添加图片", action: #selector(handlePickImages))
    configureIcon(emoticonButton, symbol: "face.smiling", label: "贴吧表情", action: #selector(handleToggleEmoticons))
    photoButton.tintColor = tint
    emoticonButton.tintColor = tint
    countLabel.font = .preferredFont(forTextStyle: .caption2)
    countLabel.textColor = .secondaryLabel
    countLabel.textAlignment = .right
    countLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

    configureIcon(sendButton, symbol: "arrow.up.circle.fill", label: "发送回复", action: #selector(handleSend))
    sendButton.setPreferredSymbolConfiguration(.init(pointSize: 29, weight: .semibold), forImageIn: .normal)
    sendButton.tintColor = tint
    spinner.hidesWhenStopped = true

    let toolbar = UIStackView(arrangedSubviews: [photoButton, emoticonButton, countLabel, sendButton])
    toolbar.alignment = .center
    toolbar.spacing = 2
    toolbar.isLayoutMarginsRelativeArrangement = true
    toolbar.directionalLayoutMargins = .init(top: 0, leading: 6, bottom: 2, trailing: 6)
    toolbar.translatesAutoresizingMaskIntoConstraints = false
    card.addSubview(toolbar)
    spinner.translatesAutoresizingMaskIntoConstraints = false
    toolbar.addSubview(spinner)

    // 竖屏时卡片随内容自适应。横屏键盘或超大字号挤压空间时，正文区可以整体滚动。
    let body = UIScrollView()
    body.translatesAutoresizingMaskIntoConstraints = false
    body.contentInsetAdjustmentBehavior = .never
    card.addSubview(body)
    let stack = UIStackView(arrangedSubviews: [header, attachmentStrip, textView, statusLabel, emoticonStrip])
    stack.axis = .vertical
    stack.translatesAutoresizingMaskIntoConstraints = false
    body.addSubview(stack)
    let fitHeight = body.heightAnchor.constraint(equalTo: stack.heightAnchor)
    fitHeight.priority = .defaultHigh
    let editorHeight = textView.heightAnchor.constraint(equalToConstant: 34)
    textHeight = editorHeight
    let attachmentHeight = attachmentStrip.heightAnchor.constraint(equalToConstant: 76)
    let emoticonHeight = emoticonStrip.heightAnchor.constraint(equalToConstant: 52)
    for height in [attachmentHeight, emoticonHeight] { height.priority = .init(999) }
    let safe = view.safeAreaLayoutGuide
    NSLayoutConstraint.activate([
      backdrop.topAnchor.constraint(equalTo: view.topAnchor),
      backdrop.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      backdrop.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      backdrop.bottomAnchor.constraint(equalTo: view.bottomAnchor),
      card.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 8),
      card.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -8),
      card.topAnchor.constraint(greaterThanOrEqualTo: safe.topAnchor, constant: 4),
      card.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor, constant: -6),
      body.topAnchor.constraint(equalTo: card.topAnchor),
      body.leadingAnchor.constraint(equalTo: card.leadingAnchor),
      body.trailingAnchor.constraint(equalTo: card.trailingAnchor),
      body.bottomAnchor.constraint(equalTo: toolbar.topAnchor),
      stack.topAnchor.constraint(equalTo: body.contentLayoutGuide.topAnchor),
      stack.bottomAnchor.constraint(equalTo: body.contentLayoutGuide.bottomAnchor),
      stack.leadingAnchor.constraint(equalTo: body.contentLayoutGuide.leadingAnchor),
      stack.trailingAnchor.constraint(equalTo: body.contentLayoutGuide.trailingAnchor),
      stack.widthAnchor.constraint(equalTo: body.frameLayoutGuide.widthAnchor),
      fitHeight, editorHeight, attachmentHeight, emoticonHeight,
      placeholderLabel.leadingAnchor.constraint(equalTo: textView.frameLayoutGuide.leadingAnchor, constant: 16),
      placeholderLabel.trailingAnchor.constraint(equalTo: textView.frameLayoutGuide.trailingAnchor, constant: -16),
      placeholderLabel.topAnchor.constraint(equalTo: textView.topAnchor, constant: 4),
      toolbar.leadingAnchor.constraint(equalTo: card.leadingAnchor),
      toolbar.trailingAnchor.constraint(equalTo: card.trailingAnchor),
      toolbar.bottomAnchor.constraint(equalTo: card.bottomAnchor),
      spinner.centerXAnchor.constraint(equalTo: sendButton.centerXAnchor),
      spinner.centerYAnchor.constraint(equalTo: sendButton.centerYAnchor),
    ])
  }

  private func configureIcon(_ button: UIButton, symbol: String, label: String, action: Selector) {
    button.setImage(UIImage(systemName: symbol), for: .normal)
    button.accessibilityLabel = label
    button.addTarget(self, action: action, for: .touchUpInside)
    NSLayoutConstraint.activate([
      button.widthAnchor.constraint(equalToConstant: 44),
      button.heightAnchor.constraint(equalToConstant: 44),
    ])
  }

  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()
    updateTextHeight()
  }

  private func updateTextHeight() {
    guard let textHeight, textView.bounds.width > 0, let font = textView.font else { return }
    let padding = textView.textContainerInset.top + textView.textContainerInset.bottom
    let measured = textView.sizeThatFits(CGSize(width: textView.bounds.width, height: .greatestFiniteMagnitude)).height
    let height = ceil(min(max(font.lineHeight + padding, measured), font.lineHeight * 5 + padding))
    guard textHeight.constant != height else { return }
    textHeight.constant = height
  }

  @objc private func handleBackdrop() {
    if photoPanel != nil {
      closePhotoPanel()
    } else if !isSubmitting {
      handleCancel()
    }
  }

  // MARK: - 交互

  func textViewDidChange(_ textView: UITextView) {
    updateTextHeight()
    updateSendState()
  }

  private func updateSendState() {
    let text = textView.text ?? ""
    placeholderLabel.isHidden = !text.isEmpty
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    let hasPayload = !trimmed.isEmpty || !selectedImageUris.isEmpty
    sendButton.isEnabled = hasPayload && !isSubmitting && !isImportingPhotos
    sendButton.alpha = isSubmitting ? 0 : (sendButton.isEnabled ? 1 : 0.45)
    photoButton.isEnabled = !isSubmitting && !isImportingPhotos && selectedImageUris.count < target.maxImageCount
    emoticonButton.isEnabled = !isSubmitting
    countLabel.text = "\(text.count) 字" + (selectedImageUris.isEmpty ? "" : " · \(selectedImageUris.count) 图")
  }

  private func syncAttachments() {
    attachmentStrip.setUris(selectedImageUris)
    attachmentStrip.isHidden = selectedImageUris.isEmpty
  }

  private func insertEmoticon(name: String) {
    TiebaSceneHaptics.fire("press")
    textView.insertText("#(\(name))")
    updateSendState()
  }

  @objc private func handleCancel() {
    saveDraftIfNeeded()
    dismiss(animated: true)
  }

  @objc private func handleToggleEmoticons() {
    TiebaSceneHaptics.fire("toggle")
    emoticonStrip.isHidden.toggle()
    emoticonButton.isSelected = !emoticonStrip.isHidden
  }

  @objc private func handlePickImages() {
    let remaining = target.maxImageCount - selectedImageUris.count
    guard photoPanel == nil, remaining > 0, !isImportingPhotos, !isSubmitting else { return }
    TiebaSceneHaptics.fire("press")
    let panel = TiebaReplyPhotoPanel(limit: remaining) { [weak self] results in
      guard let self else { return }
      self.closePhotoPanel()
      guard !results.isEmpty else { return }
      self.isImportingPhotos = true
      self.setStatus("正在读取图片…")
      self.updateSendState()
      TiebaMultiPhotoPickerDelegate.loadImages(results) { [weak self] result in
        guard let self else { return }
        self.isImportingPhotos = false
        self.setStatus(nil)
        switch result {
        case .success(let uris):
          self.selectedImageUris.append(contentsOf: uris.prefix(self.target.maxImageCount - self.selectedImageUris.count))
          self.syncAttachments()
        case .failure(let error):
          if self.view.window != nil { self.showErrorAlert(error.localizedDescription) }
        }
        self.updateSendState()
      }
    }
    photoPanel = panel
    textView.resignFirstResponder()
    card.isHidden = true
    addChild(panel)
    panel.view.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(panel.view)
    // 半屏外的区域保留给帖子和关闭手势。展开后使用同一张照片网格。
    panel.attach(to: view)
    panel.didMove(toParent: self)
    UIAccessibility.post(notification: .screenChanged, argument: panel.view)
  }

  private func closePhotoPanel() {
    guard let panel = photoPanel else { return }
    panel.willMove(toParent: nil)
    panel.view.removeFromSuperview()
    panel.removeFromParent()
    photoPanel = nil
    card.isHidden = false
    textView.becomeFirstResponder()
  }

  @objc private func handleSend() {
    submit(vcode: nil, vcodeMD5: nil, vcodeType: nil, uploadedMarkups: nil)
  }

  private func submit(
    vcode: String?,
    vcodeMD5: String?,
    vcodeType: String?,
    uploadedMarkups: [String]?
  ) {
    guard !isSubmitting, !isImportingPhotos else { return }
    let rawText = (textView.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    guard !rawText.isEmpty || !selectedImageUris.isEmpty else { return }

    isSubmitting = true
    spinner.startAnimating()
    updateSendState()
    let imageUris = selectedImageUris
    let target = self.target
    let isCaptchaRetry = vcode != nil

    Task { @MainActor in
      var resolvedMarkups = uploadedMarkups ?? []
      do {
        if uploadedMarkups == nil, !imageUris.isEmpty {
          resolvedMarkups = []
          for (index, uri) in imageUris.enumerated() {
            setStatus("正在上传图片 \(index + 1)/\(imageUris.count)…")
            let uploaded = try await TiebaImageUploadAPI.upload(fileUri: uri, forumId: target.forumId)
            resolvedMarkups.append(uploaded.inlineMarkup)
          }
        }
        setStatus("正在发送…")
        var bodyParts: [String] = []
        if !rawText.isEmpty { bodyParts.append(rawText) }
        if !resolvedMarkups.isEmpty { bodyParts.append(resolvedMarkups.joined(separator: "\n")) }
        let finalContent = bodyParts.joined(separator: "\n")

        let result: TiebaThreadActionAPI.ReplyResult
        switch target {
        case .thread(let forumId, let forumName, let threadId, _):
          result = try await TiebaThreadActionAPI.addPost(
            forumId: forumId,
            forumName: forumName,
            threadId: threadId,
            content: finalContent,
            vcode: vcode,
            vcodeMD5: vcodeMD5,
            vcodeType: vcodeType
          )
        case .floor(let forumId, let forumName, let threadId, let quotePostId, let floorNumber, let subId, let userName):
          result = try await TiebaThreadActionAPI.addPost(
            forumId: forumId,
            forumName: forumName,
            threadId: threadId,
            content: finalContent,
            quotePostId: quotePostId,
            replySubPostId: subId,
            replyUserName: userName,
            floorNumber: floorNumber,
            vcode: vcode,
            vcodeMD5: vcodeMD5,
            vcodeType: vcodeType
          )
        }
        didSubmit = true
        clearDraft()
        setStatus(nil)
        spinner.stopAnimating()
        isSubmitting = false
        TiebaSceneHaptics.fire("action-success")
        dismiss(animated: true) {
          self.onSubmitted(result)
        }
      } catch TiebaWriteAPIError.captchaRequired(let challenge) {
        setStatus(nil)
        spinner.stopAnimating()
        isSubmitting = false
        updateSendState()
        TiebaCaptchaPrompt.present(
          from: self,
          challenge: challenge,
          isRetry: isCaptchaRetry
        ) { [weak self] code in
          self?.submit(
            vcode: code,
            vcodeMD5: challenge.md5,
            vcodeType: challenge.type,
            uploadedMarkups: resolvedMarkups
          )
        }
      } catch {
        setStatus(nil)
        spinner.stopAnimating()
        isSubmitting = false
        updateSendState()
        TiebaSceneHaptics.fire("action-fail")
        let detail = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        showErrorAlert(detail.isEmpty ? "发送失败，请稍后重试" : detail)
      }
    }
  }

  private func setStatus(_ text: String?) {
    statusLabel.text = text
    statusLabel.isHidden = (text?.isEmpty ?? true)
  }

  private func showErrorAlert(_ message: String) {
    let alert = UIAlertController(title: "发送失败", message: message, preferredStyle: .alert)
    if message.contains("未登录") || message.contains("登录失败") || message.contains("缺少 tbs") {
      alert.addAction(UIAlertAction(title: "重新登录", style: .default) { [weak self] _ in
        self?.dismiss(animated: true) {
          TiebaNavigator.shared.navigate(.login)
        }
      })
      alert.addAction(UIAlertAction(title: "取消", style: .cancel))
    } else {
      alert.addAction(UIAlertAction(title: "知道了", style: .default))
    }
    present(alert, animated: true)
  }

  // MARK: - 草稿

  private func restoreDraft() {
    if let saved = TiebaKvStore.shared.get(key: target.draftKey), !saved.isEmpty {
      textView.text = saved
    }
  }

  private func saveDraftIfNeeded() {
    let text = (textView.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    if text.isEmpty {
      clearDraft()
    } else {
      try? TiebaKvStore.shared.set(key: target.draftKey, value: text)
    }
  }

  private func clearDraft() {
    try? TiebaKvStore.shared.remove(key: target.draftKey)
  }
}

// MARK: - 共享组件：已选图片缩略图条

final class TiebaComposerAttachmentStripView: UIView {
  var onRemove: ((Int) -> Void)?

  private let scrollView = UIScrollView()
  private let stack = UIStackView()

  override init(frame: CGRect) {
    super.init(frame: frame)
    scrollView.translatesAutoresizingMaskIntoConstraints = false
    scrollView.showsHorizontalScrollIndicator = false
    scrollView.contentInset = UIEdgeInsets(top: 6, left: 16, bottom: 6, right: 16)
    addSubview(scrollView)

    stack.translatesAutoresizingMaskIntoConstraints = false
    stack.axis = .horizontal
    stack.spacing = 10
    stack.alignment = .center
    scrollView.addSubview(stack)

    NSLayoutConstraint.activate([
      scrollView.topAnchor.constraint(equalTo: topAnchor),
      scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
      scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
      scrollView.bottomAnchor.constraint(equalTo: bottomAnchor),

      stack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
      stack.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
      stack.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
      stack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
      stack.heightAnchor.constraint(equalToConstant: 64),
    ])
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

  func setUris(_ uris: [String]) {
    for arranged in stack.arrangedSubviews {
      stack.removeArrangedSubview(arranged)
      arranged.removeFromSuperview()
    }
    for (index, uri) in uris.enumerated() {
      let item = UIView()
      item.translatesAutoresizingMaskIntoConstraints = false
      NSLayoutConstraint.activate([
        item.widthAnchor.constraint(equalToConstant: 64),
        item.heightAnchor.constraint(equalToConstant: 64),
      ])

      let imageView = UIImageView()
      imageView.translatesAutoresizingMaskIntoConstraints = false
      imageView.contentMode = .scaleAspectFill
      imageView.clipsToBounds = true
      imageView.layer.cornerRadius = 10
      imageView.layer.cornerCurve = .continuous
      imageView.backgroundColor = .tertiarySystemFill
      if let url = URL(string: uri), let data = try? Data(contentsOf: url) {
        imageView.image = UIImage(data: data)
      }
      item.addSubview(imageView)

      let removeButton = UIButton(type: .system)
      removeButton.translatesAutoresizingMaskIntoConstraints = false
      removeButton.setImage(UIImage(systemName: "xmark.circle.fill"), for: .normal)
      removeButton.tintColor = .white
      removeButton.backgroundColor = UIColor.black.withAlphaComponent(0.55)
      removeButton.layer.cornerRadius = 10
      removeButton.tag = index
      removeButton.addTarget(self, action: #selector(handleRemoveTap(_:)), for: .touchUpInside)
      item.addSubview(removeButton)

      NSLayoutConstraint.activate([
        imageView.topAnchor.constraint(equalTo: item.topAnchor),
        imageView.leadingAnchor.constraint(equalTo: item.leadingAnchor),
        imageView.trailingAnchor.constraint(equalTo: item.trailingAnchor),
        imageView.bottomAnchor.constraint(equalTo: item.bottomAnchor),

        removeButton.topAnchor.constraint(equalTo: item.topAnchor, constant: 2),
        removeButton.trailingAnchor.constraint(equalTo: item.trailingAnchor, constant: -2),
        removeButton.widthAnchor.constraint(equalToConstant: 20),
        removeButton.heightAnchor.constraint(equalToConstant: 20),
      ])
      stack.addArrangedSubview(item)
    }
  }

  @objc private func handleRemoveTap(_ sender: UIButton) {
    onRemove?(sender.tag)
  }
}

// MARK: - 共享组件：贴吧经典表情横向选择条

final class TiebaComposerEmoticonStripView: UIView {
  var onSelect: ((String) -> Void)?

  private let scrollView = UIScrollView()
  private let stack = UIStackView()

  private static let orderedEmoticons: [(name: String, number: Int)] = {
    var seenNumbers = Set<Int>()
    return TiebaViewModelMapper.emoticonNameMap
      .sorted { $0.value < $1.value }
      .compactMap { pair -> (String, Int)? in
        guard seenNumbers.insert(pair.value).inserted else { return nil }
        return (pair.key, pair.value)
      }
  }()

  override init(frame: CGRect) {
    super.init(frame: frame)
    backgroundColor = .secondarySystemBackground

    scrollView.translatesAutoresizingMaskIntoConstraints = false
    scrollView.showsHorizontalScrollIndicator = false
    scrollView.contentInset = UIEdgeInsets(top: 6, left: 12, bottom: 6, right: 12)
    addSubview(scrollView)

    stack.translatesAutoresizingMaskIntoConstraints = false
    stack.axis = .horizontal
    stack.spacing = 6
    stack.alignment = .center
    scrollView.addSubview(stack)

    NSLayoutConstraint.activate([
      scrollView.topAnchor.constraint(equalTo: topAnchor),
      scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
      scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
      scrollView.bottomAnchor.constraint(equalTo: bottomAnchor),

      stack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
      stack.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
      stack.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
      stack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
      stack.heightAnchor.constraint(equalToConstant: 40),
    ])

    for entry in Self.orderedEmoticons {
      let button = UIButton(type: .custom)
      button.translatesAutoresizingMaskIntoConstraints = false
      button.layer.cornerRadius = 8
      button.layer.cornerCurve = .continuous
      button.backgroundColor = .tertiarySystemFill
      button.accessibilityLabel = entry.name
      button.addAction(UIAction { [weak self] _ in
        self?.onSelect?(entry.name)
      }, for: .touchUpInside)

      let imageView = UIImageView()
      imageView.translatesAutoresizingMaskIntoConstraints = false
      imageView.contentMode = .scaleAspectFit
      imageView.isUserInteractionEnabled = false
      button.addSubview(imageView)

      let fallbackLabel = UILabel()
      fallbackLabel.translatesAutoresizingMaskIntoConstraints = false
      fallbackLabel.text = entry.name
      fallbackLabel.font = .systemFont(ofSize: 10, weight: .medium)
      fallbackLabel.textColor = .secondaryLabel
      fallbackLabel.textAlignment = .center
      fallbackLabel.isUserInteractionEnabled = false
      button.addSubview(fallbackLabel)

      NSLayoutConstraint.activate([
        button.widthAnchor.constraint(equalToConstant: 40),
        button.heightAnchor.constraint(equalToConstant: 40),
        imageView.centerXAnchor.constraint(equalTo: button.centerXAnchor),
        imageView.centerYAnchor.constraint(equalTo: button.centerYAnchor),
        imageView.widthAnchor.constraint(equalToConstant: 28),
        imageView.heightAnchor.constraint(equalToConstant: 28),
        fallbackLabel.leadingAnchor.constraint(equalTo: button.leadingAnchor, constant: 2),
        fallbackLabel.trailingAnchor.constraint(equalTo: button.trailingAnchor, constant: -2),
        fallbackLabel.centerYAnchor.constraint(equalTo: button.centerYAnchor),
      ])

      if let url = URL(string: TiebaViewModelMapper.buildEmoticonSrc(entry.number)) {
        loadImage(with: TiebaNuke.secureURL(url), into: imageView) { result in
          if case .success = result {
            fallbackLabel.isHidden = true
          }
        }
      }
      stack.addArrangedSubview(button)
    }
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

// MARK: - 共享组件：百度风控验证码弹窗（支持 H5 交互验证 type 4/5/6 + 传统图形验证）

@MainActor
enum TiebaCaptchaPrompt {
  static func present(
    from presenter: UIViewController,
    challenge: TiebaWriteCaptchaChallenge,
    isRetry: Bool = false,
    onSubmit: @escaping (String) -> Void
  ) {
    let sheet = TiebaCaptchaViewController(
      challenge: challenge,
      isRetry: isRetry,
      onSubmit: onSubmit
    )
    presenter.present(sheet, animated: true)
  }
}

private final class TiebaCaptchaViewController: UIViewController {
  private let challenge: TiebaWriteCaptchaChallenge
  private let isRetry: Bool
  private let onSubmit: (String) -> Void

  private let imageView = UIImageView()
  private let textField = UITextField()
  private var webView: WKWebView?
  private let loadingSpinner = UIActivityIndicatorView(style: .medium)
  private let statusLabel = UILabel()
  private var didComplete = false

  init(
    challenge: TiebaWriteCaptchaChallenge,
    isRetry: Bool,
    onSubmit: @escaping (String) -> Void
  ) {
    self.challenge = challenge
    self.isRetry = isRetry
    self.onSubmit = onSubmit
    super.init(nibName: nil, bundle: nil)
    modalPresentationStyle = .pageSheet
    if challenge.isWebCaptcha {
      isModalInPresentation = true
    }
    if let sheet = sheetPresentationController {
      sheet.detents = challenge.isWebCaptcha ? [.large()] : [.medium()]
      sheet.prefersGrabberVisible = true
      sheet.preferredCornerRadius = 24
      sheet.prefersScrollingExpandsWhenScrolledToEdge = false
    }
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .systemBackground

    let headerRow = UIStackView()
    headerRow.translatesAutoresizingMaskIntoConstraints = false
    headerRow.axis = .horizontal
    headerRow.alignment = .center

    let cancelButton = UIButton(type: .system)
    cancelButton.setTitle("取消", for: .normal)
    cancelButton.titleLabel?.font = .systemFont(ofSize: 16, weight: .regular)
    cancelButton.addAction(UIAction { [weak self] _ in
      self?.dismiss(animated: true)
    }, for: .touchUpInside)

    let titleLabel = UILabel()
    titleLabel.text = "安全验证"
    titleLabel.font = .systemFont(ofSize: 17, weight: .semibold)
    titleLabel.textAlignment = .center

    let rightSlot: UIView
    if challenge.isWebCaptcha {
      let reloadButton = UIButton(type: .system)
      reloadButton.setTitle("刷新", for: .normal)
      reloadButton.titleLabel?.font = .systemFont(ofSize: 16, weight: .regular)
      reloadButton.addAction(UIAction { [weak self] _ in
        self?.loadWebCaptcha()
      }, for: .touchUpInside)
      rightSlot = reloadButton
    } else {
      let spacer = UIView()
      spacer.widthAnchor.constraint(equalToConstant: 44).isActive = true
      rightSlot = spacer
    }

    headerRow.addArrangedSubview(cancelButton)
    headerRow.addArrangedSubview(titleLabel)
    headerRow.addArrangedSubview(rightSlot)
    cancelButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
    rightSlot.widthAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true

    statusLabel.text = promptText()
    statusLabel.font = .systemFont(ofSize: 13)
    statusLabel.textColor = isRetry ? .systemRed : .secondaryLabel
    statusLabel.textAlignment = .center
    statusLabel.numberOfLines = 0
    statusLabel.translatesAutoresizingMaskIntoConstraints = false

    view.addSubview(headerRow)
    view.addSubview(statusLabel)

    NSLayoutConstraint.activate([
      headerRow.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 14),
      headerRow.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
      headerRow.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
      headerRow.heightAnchor.constraint(equalToConstant: 36),

      statusLabel.topAnchor.constraint(equalTo: headerRow.bottomAnchor, constant: 6),
      statusLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
      statusLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
    ])

    if challenge.isWebCaptcha {
      setUpWebCaptcha()
    } else {
      setUpImageCaptcha()
    }
  }

  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    if !challenge.isWebCaptcha {
      textField.becomeFirstResponder()
    }
  }

  private func promptText() -> String {
    if isRetry {
      return "验证未通过，请重新完成安全验证"
    }
    switch challenge.type {
    case "4":
      return "百度贴吧需要完成点选验证，请按提示依次点击下方文字"
    case "5":
      return "百度贴吧需要完成滑块验证，请拖动滑块拼合图形"
    case "6":
      return "请完成下方安全验证，通过后自动重新发送"
    default:
      return "百度贴吧需要完成安全验证，请输入下方图形验证码"
    }
  }

  // MARK: - H5 交互验证码（type 4 / 5 / 6）

  private func setUpWebCaptcha() {
    let config = WKWebViewConfiguration()
    config.websiteDataStore = .default()
    config.defaultWebpagePreferences.allowsContentJavaScript = true
    config.defaultWebpagePreferences.preferredContentMode = .mobile
    let wv = WKWebView(frame: .zero, configuration: config)
    wv.translatesAutoresizingMaskIntoConstraints = false
    wv.navigationDelegate = self
    wv.backgroundColor = .systemBackground
    wv.isOpaque = false
    wv.scrollView.bounces = false
    wv.layer.cornerRadius = 14
    wv.layer.cornerCurve = .continuous
    wv.clipsToBounds = true
    webView = wv

    loadingSpinner.translatesAutoresizingMaskIntoConstraints = false
    loadingSpinner.hidesWhenStopped = true

    view.addSubview(wv)
    view.addSubview(loadingSpinner)

    NSLayoutConstraint.activate([
      wv.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 12),
      wv.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
      wv.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
      wv.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -12),

      loadingSpinner.centerXAnchor.constraint(equalTo: wv.centerXAnchor),
      loadingSpinner.centerYAnchor.constraint(equalTo: wv.centerYAnchor),
    ])

    loadWebCaptcha()
  }

  private func loadWebCaptcha() {
    guard let wv = webView else { return }
    let rawPageURL = challenge.webCaptchaPageURL
    guard let url = URL(string: rawPageURL), !rawPageURL.isEmpty else {
      statusLabel.text = "安全验证页面地址为空，请取消后重试"
      statusLabel.textColor = .systemRed
      return
    }
    loadingSpinner.startAnimating()
    syncCookiesToWebKit(webView: wv)
    var request = URLRequest(url: url)
    let cookieHeader = buildWebCookieHeader()
    if !cookieHeader.isEmpty {
      request.setValue(cookieHeader, forHTTPHeaderField: "Cookie")
    }
    wv.load(request)
  }

  private func syncCookiesToWebKit(webView: WKWebView) {
    let store = webView.configuration.websiteDataStore.httpCookieStore
    for cookie in HTTPCookieStorage.shared.cookies ?? [] {
      store.setCookie(cookie, completionHandler: nil)
    }
    let snapshot = TiebaBackgroundSnapshot.shared
    let pairs: [(String, String)] = [
      ("BDUSS", snapshot.bduss),
      ("STOKEN", snapshot.stoken),
      ("BAIDUID", TiebaSocialAPI.effectiveBaiduId(from: snapshot)),
      ("BAIDUZID", TiebaSocialAPI.effectiveZid(from: snapshot)),
    ]
    for (name, value) in pairs where !value.isEmpty {
      if let cookie = HTTPCookie(properties: [
        .name: name,
        .value: value,
        .domain: ".baidu.com",
        .path: "/",
        .secure: true,
      ]) {
        store.setCookie(cookie, completionHandler: nil)
      }
    }
  }

  private func buildWebCookieHeader() -> String {
    let snapshot = TiebaBackgroundSnapshot.shared
    var parts: [String] = []
    if !snapshot.bduss.isEmpty { parts.append("BDUSS=\(snapshot.bduss)") }
    if !snapshot.stoken.isEmpty { parts.append("STOKEN=\(snapshot.stoken)") }
    let baiduid = TiebaSocialAPI.effectiveBaiduId(from: snapshot)
    if !baiduid.isEmpty { parts.append("BAIDUID=\(baiduid)") }
    let validZid = TiebaSocialAPI.effectiveZid(from: snapshot)
    if !validZid.isEmpty { parts.append("BAIDUZID=\(validZid)") }
    return parts.joined(separator: "; ")
  }

  // MARK: - 传统图片验证码

  private func setUpImageCaptcha() {
    imageView.contentMode = .scaleAspectFit
    imageView.backgroundColor = .secondarySystemBackground
    imageView.layer.cornerRadius = 12
    imageView.layer.cornerCurve = .continuous
    imageView.clipsToBounds = true
    if let url = URL(string: challenge.picURL), !challenge.picURL.isEmpty {
      loadImage(with: TiebaNuke.secureURL(url), into: imageView)
    }

    textField.placeholder = "输入上方验证码"
    textField.borderStyle = .roundedRect
    textField.autocapitalizationType = .none
    textField.autocorrectionType = .no
    textField.returnKeyType = .done

    var submitConfig = UIButton.Configuration.filled()
    submitConfig.title = "确认提交"
    submitConfig.cornerStyle = .large
    submitConfig.baseBackgroundColor = TiebaChromeTheme.current.tint
    let submitButton = UIButton(configuration: submitConfig, primaryAction: UIAction { [weak self] _ in
      guard let self else { return }
      let code = (self.textField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
      guard !code.isEmpty else { return }
      self.completeWithCode(code)
    })

    let stack = UIStackView(arrangedSubviews: [imageView, textField, submitButton])
    stack.translatesAutoresizingMaskIntoConstraints = false
    stack.axis = .vertical
    stack.spacing = 12
    view.addSubview(stack)

    NSLayoutConstraint.activate([
      stack.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 16),
      stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
      stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
      imageView.heightAnchor.constraint(equalToConstant: 88),
      textField.heightAnchor.constraint(equalToConstant: 44),
      submitButton.heightAnchor.constraint(equalToConstant: 46),
    ])
  }

  // MARK: - 结果回传与 JS 桥接

  private func completeWithCode(_ code: String) {
    guard !didComplete else { return }
    didComplete = true
    let clean = code.trimmingCharacters(in: .whitespacesAndNewlines)
    dismiss(animated: true) {
      self.onSubmit(clean)
    }
  }

  /// 调用网页上的 `window.<function>(...)`，参数按 JSON 字符串安全转义。
  private func runJavaScript(function: String, args: [String]) {
    guard let wv = webView else { return }
    let validName = function.range(of: #"^[A-Za-z_$][A-Za-z0-9_$]*$"#, options: .regularExpression) != nil
    guard validName else { return }
    let encodedArgs = args.map { Self.jsStringLiteral($0) }.joined(separator: ",")
    wv.evaluateJavaScript("window.\(function)(\(encodedArgs))", completionHandler: nil)
  }

  private static func jsStringLiteral(_ value: String) -> String {
    guard let data = try? JSONSerialization.data(withJSONObject: [value]),
          let arrayText = String(data: data, encoding: .utf8),
          arrayText.count >= 2
    else {
      return "\"\""
    }
    return String(arrayText.dropFirst().dropLast())
  }

  /// 从 `objc:name(arg)` 中取出括号内的参数并 URL 解码。
  private static func callbackArgument(from urlString: String) -> String? {
    guard let open = urlString.firstIndex(of: "("),
          let close = urlString.lastIndex(of: ")"),
          open < close
    else { return nil }
    let raw = String(urlString[urlString.index(after: open)..<close])
    return raw.removingPercentEncoding ?? raw
  }

  /// 解析 `objc:jsSubmit(handleFreshCaptcha,<vcode>)` 或 `objc:jsSubmit(<vcode>)`：
  /// 贴吧 `/mo/q/captcha` 的 `aio_*.js` 会以 `objc:jsSubmit(handleFreshCaptcha,<vcode>)` 回传，
  /// 首位若为 JS 回调名（字母/下划线开头），剥离回调名只取真正的 `<vcode>`。
  private static func extractSubmitVcode(from rawArg: String) -> String {
    if let comma = rawArg.firstIndex(of: ",") {
      let head = rawArg[..<comma].trimmingCharacters(in: .whitespaces)
      if let first = head.first, first.isLetter || first == "_" || first == "$" {
        return String(rawArg[rawArg.index(after: comma)...]).trimmingCharacters(in: .whitespaces)
      }
    }
    return rawArg.trimmingCharacters(in: .whitespaces)
  }

  private func handleObjcCallback(_ urlString: String) {
    let decodedArg = Self.callbackArgument(from: urlString)
    if urlString.contains("loadReady") {
      runJavaScript(
        function: "handleFreshCaptcha",
        args: [challenge.picURL, challenge.slideImg, challenge.textImg]
      )
    } else if urlString.contains("jsChangeVcode") {
      let callback = (decodedArg?.isEmpty == false) ? decodedArg! : "handleFreshCaptcha"
      runJavaScript(function: callback, args: [challenge.picURL])
    } else if urlString.contains("jsSubmit") {
      if let decodedArg {
        let code = Self.extractSubmitVcode(from: decodedArg)
        if !code.isEmpty { completeWithCode(code) }
      }
    } else if urlString.contains("jsChangePosition") {
      if let decodedArg {
        let code = Self.extractSubmitVcode(from: decodedArg)
        if !code.isEmpty { completeWithCode(code) }
      }
    } else if urlString.contains("jsAiCodeBack") {
      let trimmed = decodedArg?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
      if trimmed.isEmpty || trimmed == "0" {
        dismiss(animated: true)
      } else {
        completeWithCode(trimmed)
      }
    }
  }
}

extension TiebaCaptchaViewController: WKNavigationDelegate {
  func webView(
    _ webView: WKWebView,
    decidePolicyFor navigationAction: WKNavigationAction,
    decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void
  ) {
    let urlString = navigationAction.request.url?.absoluteString ?? ""
    if urlString.lowercased().hasPrefix("objc:") {
      handleObjcCallback(urlString)
      decisionHandler(.cancel)
      return
    }
    decisionHandler(.allow)
  }

  func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
    loadingSpinner.stopAnimating()
  }

  func webView(
    _ webView: WKWebView,
    didFailProvisionalNavigation navigation: WKNavigation!,
    withError error: Error
  ) {
    let nsError = error as NSError
    if nsError.domain == NSURLErrorDomain, nsError.code == NSURLErrorCancelled { return }
    if nsError.domain == "WebKitErrorDomain", nsError.code == 102 || nsError.code == 101 { return }
    loadingSpinner.stopAnimating()
    statusLabel.text = "验证页加载失败：\(error.localizedDescription)，可点右上角刷新"
    statusLabel.textColor = .systemRed
  }

  func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
    let nsError = error as NSError
    if nsError.domain == NSURLErrorDomain, nsError.code == NSURLErrorCancelled { return }
    if nsError.domain == "WebKitErrorDomain", nsError.code == 102 || nsError.code == 101 { return }
    loadingSpinner.stopAnimating()
    statusLabel.text = "验证页加载失败：\(error.localizedDescription)，可点右上角刷新"
    statusLabel.textColor = .systemRed
  }
}
