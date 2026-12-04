import Foundation

/// 贴吧图源 URL 归一：http 一律升级 https（全仓同约定），再解析成 URL。
/// 从 UI/Media/TiebaPhotoBrowserTypes.swift 的 TiebaPhotoItem.normalizedURL 下沉而来：
/// "按偏好选哪张图 + URL 怎么归一"是纯口径，列表行模型与查看器都要按同一份实现走，
/// 留在媒体层会把行模型拖成它的下游。TiebaPhotoItem.normalizedURL 仍保留为转发入口。
enum TiebaImageURL {
  static func normalized(_ raw: String) -> URL? {
    let upgraded = raw.hasPrefix("http://") ? "https://" + raw.dropFirst("http://".count) : raw
    return URL(string: upgraded)
  }
}

/// 只用于把屏上缩略图配给同一张照片。Nuke 下载、缓存和原图操作始终使用完整 URL。
enum TiebaImagePreviewKey: Hashable {
  case url(URL)
  case forumPicture(String)

  init(_ url: URL) {
    let id = url.deletingPathExtension().lastPathComponent
    if let host = url.host?.lowercased(), Self.forumImageHosts.contains(host), url.path.hasPrefix("/forum/"),
       [32, 40].contains(id.utf8.count), id.allSatisfy({ $0.isASCII && $0.isHexDigit }) {
      self = .forumPicture(id.lowercased())
    } else {
      self = .url(url)
    }
  }

  private static let forumImageHosts = ["tiebapic.baidu.com", "imgsrc.baidu.com", "imgsa.baidu.com"]
}
