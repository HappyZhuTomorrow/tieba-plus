// 列表→详情携带已知的吧信息和已显示的缩略图。
//
// 原生语义 = 一次性交付：点卡片写入、帖子页首帧按同 id 消费一次即失效。不需要 TTL，
// 也不在 id 不符时清缓存——交付窗口只有"点击到下一屏首帧"，一次消费即无残留。
// 只在主线程读写。
import UIKit

struct TiebaThreadSnapshot {
  var id = ""
  var title = ""
  var authorName = ""
  var authorPortrait = ""
  var abstract = ""
  var imageURL: URL?
  var imageWidth = 0.0
  var imageHeight = 0.0
  private struct Preview {
    weak var image: UIImage?
  }
  // 列表或 Nuke 释放位图后，这份导航快照也随之放手。
  private var previews: [TiebaImagePreviewKey: Preview] = [:]
  var thumbnailImage: UIImage? { imageURL.flatMap { previews[TiebaImagePreviewKey($0)]?.image } }

  func thumbnail(for image: TiebaThreadImage) -> UIImage? {
    guard !previews.isEmpty else { return nil }
    for raw in [image.src, image.originSrc, image.bigSrc] {
      if let url = TiebaRowDict.sanitizedURL(raw), let preview = previews[TiebaImagePreviewKey(url)]?.image {
        return preview
      }
    }
    return nil
  }
  /// 卡片所属吧：顶栏右侧的吧按钮在首包落地前就靠它画（否则按钮"突然"出现，
  /// 用户 2026-09-25 实证）。深链无快照时仍等首包。
  var forumName = ""
  var forumAvatarURL: URL?
}

extension TiebaThreadSnapshot {
  /// 信息流卡片行 → 快照（点卡片时写入；与 JS 的 setThreadSnapshot(thread) 同源）。
  init(row: TiebaFeedRowModel, thumbnailAt: (Int) -> UIImage? = { _ in nil }) {
    self.init()
    id = row.threadId
    title = row.titleText
    authorName = row.displayName
    authorPortrait = row.avatarURL?.absoluteString ?? ""
    abstract = row.abstractText
    let image = row.media.first
    imageURL = image?.url
    imageWidth = image?.width ?? 0
    imageHeight = image?.height ?? 0
    forumName = row.forumName
    forumAvatarURL = row.forumAvatarURL
    for (index, media) in row.media.prefix(TiebaFeedRowLayout.maxImagesPerRow).enumerated() {
      guard let thumbnail = thumbnailAt(index) else { continue }
      let preview = Preview(image: thumbnail)
      for url in [media.url, media.originURL, media.animatedURL].compactMap({ $0 }) {
        previews[TiebaImagePreviewKey(url)] = preview
      }
    }
  }
}

@MainActor
enum TiebaThreadSnapshots {
  private static var cached: TiebaThreadSnapshot?

  static func set(_ snapshot: TiebaThreadSnapshot) {
    guard !snapshot.id.isEmpty else { return }
    cached = snapshot
  }

  /// 首帧消费一次：同 id 才命中并取走；id 不符不动缓存（留给它自己的帖子页）。
  static func consume(id: String) -> TiebaThreadSnapshot? {
    guard let snapshot = cached, snapshot.id == id else { return nil }
    cached = nil
    return snapshot
  }

  /// 只读探查（**不消费**）：转场层用它判断"这次跳帖是不是点卡片进来的"。
  /// 是 → 才为这一跳打开 Hero；否则走系统原生 push（见 TiebaNavigator 的 heroArmed 说明）。
  static func peek(id: String) -> TiebaThreadSnapshot? {
    guard let snapshot = cached, snapshot.id == id else { return nil }
    return snapshot
  }
}
