// 帖子内原生投票卡片（挂在主贴行 .hero 内容末尾、全部回复工具栏之上）。
//
// 遵循列表行“测多少画多少”契约：measureHeight(poll:width:) 为纯算术测量，可在后台线程调用；
// layoutSubviews 与 configure 共享同一套几何常量，避免滚动抖动或二次布局。
import UIKit

final class TiebaThreadPollCardView: UIView {
  var onVote: (([Int32]) -> Void)?

  nonisolated private static let padding: CGFloat = 14
  nonisolated private static let headerHeight: CGFloat = 42
  nonisolated private static let optionHeight: CGFloat = 44
  nonisolated private static let optionSpacing: CGFloat = 8
  nonisolated private static let submitHeight: CGFloat = 40
  nonisolated private static let submitTopGap: CGFloat = 12

  private var poll: TiebaThreadPoll?
  private var palette: TiebaFeedRowPalette = .default
  private var selectedIds: Set<Int32> = []

  private let titleLabel = UILabel()
  private let metaLabel = UILabel()
  private var optionButtons: [TiebaPollOptionRowControl] = []
  private let submitButton = UIButton(type: .system)

  override init(frame: CGRect) {
    super.init(frame: frame)
    layer.cornerRadius = 14
    layer.cornerCurve = .continuous
    clipsToBounds = true

    titleLabel.font = .systemFont(ofSize: 15, weight: .semibold)
    titleLabel.numberOfLines = 1
    titleLabel.lineBreakMode = .byTruncatingTail
    addSubview(titleLabel)

    metaLabel.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
    metaLabel.numberOfLines = 1
    addSubview(metaLabel)

    submitButton.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
    submitButton.layer.cornerRadius = 10
    submitButton.layer.cornerCurve = .continuous
    submitButton.addTarget(self, action: #selector(handleSubmit), for: .touchUpInside)
    addSubview(submitButton)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

  nonisolated static func measureHeight(poll: TiebaThreadPoll, width _: CGFloat) -> CGFloat {
    let count = poll.options.count
    guard count > 0 else { return 0 }
    var height = padding + headerHeight + 8
    height += CGFloat(count) * optionHeight + CGFloat(max(count - 1, 0)) * optionSpacing
    if !poll.isPolled && !poll.isClosed {
      height += submitTopGap + submitHeight
    }
    height += padding
    return height
  }

  func configure(poll: TiebaThreadPoll, palette: TiebaFeedRowPalette) {
    let changedPoll = self.poll != poll
    self.poll = poll
    self.palette = palette
    if changedPoll {
      selectedIds = poll.polledIds
    }

    backgroundColor = TiebaAccessibleColors.nestedSurface
    titleLabel.text = poll.title.isEmpty ? "投票" : poll.title
    titleLabel.textColor = palette.text

    var metaParts: [String] = [poll.isMulti ? "多选" : "单选"]
    if poll.totalNum > 0 { metaParts.append("\(poll.totalNum) 人参与") }
    if poll.isClosed {
      metaParts.append("已结束")
    } else if poll.isPolled {
      metaParts.append("已投票")
    }
    metaLabel.text = metaParts.joined(separator: " · ")
    metaLabel.textColor = TiebaAccessibleColors.metadata

    while optionButtons.count < poll.options.count {
      let row = TiebaPollOptionRowControl()
      row.addTarget(self, action: #selector(handleOptionTap(_:)), for: .touchUpInside)
      addSubview(row)
      optionButtons.append(row)
    }
    while optionButtons.count > poll.options.count {
      optionButtons.removeLast().removeFromSuperview()
    }

    refreshOptionStates()
    setNeedsLayout()
  }

  private func refreshOptionStates() {
    guard let poll else { return }
    let showResult = poll.isPolled || poll.isClosed
    let totalVotes = max(poll.options.reduce(Int64(0)) { $0 + $1.num }, max(poll.totalPoll, 1))

    for (index, option) in poll.options.enumerated() where optionButtons.indices.contains(index) {
      let row = optionButtons[index]
      row.tag = index
      let isSelected = showResult ? poll.polledIds.contains(option.id) : selectedIds.contains(option.id)
      let ratio = showResult ? CGFloat(option.num) / CGFloat(totalVotes) : 0
      row.configure(
        text: option.text,
        votes: option.num,
        ratio: ratio,
        isSelected: isSelected,
        showResult: showResult,
        isMulti: poll.isMulti,
        palette: palette
      )
      row.isEnabled = !showResult
    }

    submitButton.isHidden = showResult
    if !showResult {
      let enabled = !selectedIds.isEmpty
      submitButton.setTitle(enabled ? "提交投票" : "请选择选项", for: .normal)
      submitButton.isEnabled = enabled
      submitButton.backgroundColor = enabled ? palette.primary : .tertiarySystemFill
      submitButton.setTitleColor(enabled ? .white : TiebaAccessibleColors.metadata, for: .normal)
    }
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    let pad = Self.padding
    let contentW = max(bounds.width - pad * 2, 0)
    titleLabel.frame = CGRect(x: pad, y: pad, width: contentW, height: 22)
    metaLabel.frame = CGRect(x: pad, y: pad + 24, width: contentW, height: 16)

    var y = pad + Self.headerHeight + 8
    for (index, row) in optionButtons.enumerated() {
      if index > 0 { y += Self.optionSpacing }
      row.frame = CGRect(x: pad, y: y, width: contentW, height: Self.optionHeight)
      y += Self.optionHeight
    }

    if !submitButton.isHidden {
      y += Self.submitTopGap
      submitButton.frame = CGRect(x: pad, y: y, width: contentW, height: Self.submitHeight)
    }
  }

  @objc private func handleOptionTap(_ sender: TiebaPollOptionRowControl) {
    guard let poll, !poll.isPolled, !poll.isClosed, poll.options.indices.contains(sender.tag) else { return }
    TiebaSceneHaptics.fire("toggle")
    let optionId = poll.options[sender.tag].id
    if poll.isMulti {
      if selectedIds.contains(optionId) {
        selectedIds.remove(optionId)
      } else {
        selectedIds.insert(optionId)
      }
    } else {
      selectedIds = [optionId]
    }
    refreshOptionStates()
  }

  @objc private func handleSubmit() {
    guard let poll, !poll.isPolled, !poll.isClosed, !selectedIds.isEmpty else { return }
    TiebaSceneHaptics.fire("press")
    onVote?(Array(selectedIds).sorted())
  }
}

private final class TiebaPollOptionRowControl: UIControl {
  private let progressFill = UIView()
  private let iconView = UIImageView()
  private let textLabel = UILabel()
  private let statLabel = UILabel()
  private var fillRatio: CGFloat = 0

  override init(frame: CGRect) {
    super.init(frame: frame)
    layer.cornerRadius = 10
    layer.cornerCurve = .continuous
    layer.borderWidth = 1
    clipsToBounds = true

    progressFill.isUserInteractionEnabled = false
    addSubview(progressFill)

    iconView.contentMode = .scaleAspectFit
    iconView.isUserInteractionEnabled = false
    addSubview(iconView)

    textLabel.font = .systemFont(ofSize: 14, weight: .medium)
    textLabel.numberOfLines = 1
    textLabel.lineBreakMode = .byTruncatingTail
    textLabel.isUserInteractionEnabled = false
    addSubview(textLabel)

    statLabel.font = .monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
    statLabel.textAlignment = .right
    statLabel.isUserInteractionEnabled = false
    addSubview(statLabel)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

  func configure(
    text: String,
    votes: Int64,
    ratio: CGFloat,
    isSelected: Bool,
    showResult: Bool,
    isMulti: Bool,
    palette: TiebaFeedRowPalette
  ) {
    fillRatio = min(max(ratio, 0), 1)
    backgroundColor = TiebaAccessibleColors.elevatedSurface
    layer.borderColor = (isSelected ? palette.primary : UIColor.separator.withAlphaComponent(0.45)).cgColor
    progressFill.isHidden = !showResult
    progressFill.backgroundColor = (isSelected ? palette.primary : TiebaAccessibleColors.metadata)
      .withAlphaComponent(isSelected ? 0.18 : 0.10)

    let symbol: String
    if showResult {
      symbol = isSelected ? "checkmark.circle.fill" : "circle"
    } else if isMulti {
      symbol = isSelected ? "checkmark.square.fill" : "square"
    } else {
      symbol = isSelected ? "largecircle.fill.circle" : "circle"
    }
    iconView.isHidden = showResult && !isSelected
    iconView.image = UIImage(
      systemName: symbol,
      withConfiguration: UIImage.SymbolConfiguration(pointSize: 16, weight: .medium)
    )
    iconView.tintColor = isSelected ? palette.primary : TiebaAccessibleColors.metadata

    textLabel.text = text
    textLabel.textColor = palette.text

    statLabel.isHidden = !showResult
    if showResult {
      let pct = Int((fillRatio * 100).rounded())
      statLabel.text = "\(votes)票 · \(pct)%"
      statLabel.textColor = isSelected ? palette.primary : TiebaAccessibleColors.metadata
    }
    setNeedsLayout()
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    progressFill.frame = CGRect(x: 0, y: 0, width: bounds.width * fillRatio, height: bounds.height)
    let pad: CGFloat = 12
    var left = pad
    if !iconView.isHidden {
      iconView.frame = CGRect(x: left, y: (bounds.height - 18) / 2, width: 18, height: 18)
      left += 26
    }
    var right = bounds.width - pad
    if !statLabel.isHidden {
      statLabel.sizeToFit()
      let w = min(ceil(statLabel.bounds.width) + 4, bounds.width * 0.4)
      statLabel.frame = CGRect(x: right - w, y: 0, width: w, height: bounds.height)
      right -= w + 8
    }
    textLabel.frame = CGRect(x: left, y: 0, width: max(right - left, 0), height: bounds.height)
  }
}
