// 从 TiebaPhotoBrowser.swift 拆出（H10 千行文件拆分）：过渡/错误/图片加载/动作等值类型。
// 纯搬运：整类型逐字搬走。

import JXPhotoBrowser
import Nuke
import UIKit

/// item 的值类型投影；调用方（列表/帖子页/吧页/资料页）从行模型直构，
/// url 非法的条目由调用方丢弃（不再有字典编组与解析回值）。
/// public + Sendable：present（公开入口）的入参，跨主队列派发只带值。
public struct TiebaPhotoItem: Sendable {
  let url: URL
  let previewURL: URL
  let originUrl: URL?
  let animatedUrl: URL?
  let isLong: Bool
  let width: CGFloat
  let height: CGFloat

  public init(
    url: URL,
    thumbUrl: URL?,
    originUrl: URL? = nil,
    animatedUrl: URL? = nil,
    isGif _: Bool = false,
    isLong: Bool,
    width: Double,
    height: Double,
    canViewOriginal _: Bool = false
  ) {
    self.url = url
    self.previewURL = TiebaNuke.secureURL(thumbUrl ?? url)
    self.originUrl = originUrl
    self.animatedUrl = animatedUrl
    self.isLong = isLong
    self.width = CGFloat(width)
    self.height = CGFloat(height)
  }

  init?(image: TiebaThreadImage) {
    let display = Self.normalizedURL(image.src)
    let big = Self.normalizedURL(image.bigSrc)
    let origin = Self.normalizedURL(image.originSrc)
    guard let url = display ?? big ?? origin else { return nil }
    self.init(
      url: url, thumbUrl: display, originUrl: origin ?? big, animatedUrl: big,
      isLong: image.isTall, width: image.width, height: image.height
    )
  }

  /// 长图判据（与 RN 侧 ImageViewer.tsx:318-330 同规则，仅在有真实尺寸
  /// 时生效；服务端 isLongPic 对"稍高于屏"的图会误判，故几何为准）：
  /// fit-width 显示高度 > 1.3 倍容器高。尺寸未知时退化为 isLong 标记。
  func isLongImage(in containerSize: CGSize) -> Bool {
    guard width > 0, height > 0, containerSize.width > 0, containerSize.height > 0 else {
      return isLong
    }
    return (containerSize.width * height) / width > containerSize.height * 1.3
  }

  /// 贴吧图源 http:// 一律升级 https（与 TiebaNuke.secureURL 同约定）。
  static func normalizedURL(_ raw: String) -> URL? {
    guard !raw.isEmpty else { return nil }
    return TiebaImageURL.normalized(raw)
  }
}

/// 转场起点（值类型；present 允许从任意线程调用，只把 Sendable 值送进主线程）。
/// frame = 源图片视图的窗口坐标矩形（视图测量），宽/高 < 2 视为无起点（框架 Fade）。
/// public：present 的入参形态（与 TiebaPhotoItem 同一公开面）。
public struct TiebaPhotoTransition: Sendable {
  let frame: CGRect?
  let contextTitle: String?

  public init(frame: CGRect?, contextTitle: String?) {
    self.frame = frame
    self.contextTitle = contextTitle
  }

  /// 页头 payload 的测量矩形（frameX/Y/W/H 四键齐且宽高 > 0）→ frame；缺键/非正
  /// 返回 nil。字典只在这条"视图测量几何"通路上存在（协议 onAction 约定），
  /// 领域数据一律不进字典。
  static func measuredFrame(in payload: [String: Any]) -> CGRect? {
    guard let x = (payload["frameX"] as? NSNumber)?.doubleValue,
          let y = (payload["frameY"] as? NSNumber)?.doubleValue,
          let w = (payload["frameW"] as? NSNumber)?.doubleValue,
          let h = (payload["frameH"] as? NSNumber)?.doubleValue,
          w > 0, h > 0 else { return nil }
    return CGRect(x: x, y: y, width: w, height: h)
  }
}

// MARK: - 错误

enum TiebaPhotoBrowserError: LocalizedError {
  case permissionDenied
  case saveFailed
  case invalidImageData
  case incompleteGif

  var errorDescription: String? {
    switch self {
    case .permissionDenied: return "PERMISSION_DENIED"
    case .saveFailed: return "无法保存图片到相册"
    case .invalidImageData: return "图片数据无效"
    case .incompleteGif: return "动图数据不完整"
    }
  }
}

// MARK: - Nuke 接缝

/// TiebaNuke（并行任务）唯一接缝：共享 pipeline + 目标像素尺寸降采样。
/// Nuke 13 API 依据 vendored 源码 Sources/Nuke（ImageRequest(url:processors:) +
/// ImagePipeline.image(for:) async / imageTask(with:).response / data(for:)；
/// 闭包式 loadData 无 queue 参数，见 Deprecated.swift）。
/// ⚠️ 依赖：TiebaNative.podspec 必须加 s.dependency 'Nuke/Core'，否则 import 失败。
enum TiebaPhotoBrowserImageLoader {
  struct LoadedImage: Sendable {
    let url: URL
    let container: ImageContainer
  }

  /// 复用行内已下载的动画和展示图。仅翻到没有缩略图的新页时，允许取独立的预览档。
  static func preview(_ item: TiebaPhotoItem, hasThumbnail: Bool) async throws -> LoadedImage {
    for case let url? in [item.animatedUrl, item.originUrl, item.previewURL] {
      let url = TiebaNuke.secureURL(url)
      if TiebaNuke.isKnownGIF(url), let gif = try? await loadImage(at: url, cacheOnly: true),
         TiebaNuke.isGIFContainer(gif.container) { return gif }
      try Task.checkCancellation()
    }
    let originalURL = TiebaNuke.secureURL(item.originUrl ?? item.url)
    return try await loadImage(at: item.previewURL, cacheOnly: hasThumbnail || item.previewURL == originalURL)
  }

  static func original(_ item: TiebaPhotoItem) async throws -> LoadedImage {
    let url = TiebaNuke.secureURL(item.originUrl ?? item.url)
    let alternate = item.animatedUrl.map(TiebaNuke.secureURL)
    // 部分帖子把动画放在独立地址，原图地址只返回静态封面。
    if let alternate, alternate != url,
       await TiebaNuke.probeGIF(alternate) == true {
      try Task.checkCancellation()
      if let animation = try? await loadImage(at: alternate) { return animation }
    }
    try Task.checkCancellation()
    let original = try await loadImage(at: url)
    let display = TiebaNuke.secureURL(item.url)
    if !TiebaNuke.isGIFContainer(original.container), display != url, display != alternate,
       await TiebaNuke.probeGIF(display) == true {
      try Task.checkCancellation()
      if let animation = try? await loadImage(at: display) { return animation }
    }
    return original
  }

  static func loadImage(at url: URL, cacheOnly: Bool = false) async throws -> LoadedImage {
    // 无 resize 处理器，保留捏合放大所需的原始像素和 GIF 播放所需的帧数据。
    let request = ImageRequest(url: url, options: cacheOnly ? [.returnCacheDataDontLoad] : [])
    let response = try await TiebaNuke.pipeline.imageTask(with: request).response
    guard !response.isPreview else { throw TiebaPhotoBrowserError.invalidImageData }
    return LoadedImage(url: url, container: response.container)
  }

  /// 原始字节 async 版（信息流图片动作与查看器共用：同一管线 → Referer/DataCache
  /// 与展示路径一致；不要再手写 URLSession，见 TiebaNuke 文件头）。
  static func data(_ url: URL) async throws -> Data {
    let request = ImageRequest(url: TiebaNuke.secureURL(url))
    let (data, _) = try await TiebaNuke.pipeline.data(for: request)
    return data
  }

  /// 原始字节（保存/分享用：GIF 保动画、图片保原始质量）。走同一管线的数据
  /// 层 → Referer/磁盘缓存与展示路径一致；progress 在主线程回调 0…1。
  /// Nuke 13：闭包式 loadData 去掉了 `queue:` 参数（回调固定 MainActor，
  /// 形参类型为 @MainActor @Sendable；Nuke 12 才有 queue 形参）。
  /// 两个闭包形参同样标 `@MainActor @Sendable` 与 Nuke 的形参对齐：它们被
  /// Nuke 的主 actor 闭包捕获，不标就是"发送非 Sendable 闭包"。
  static func data(
    _ url: URL,
    progress: (@MainActor @Sendable (Double) -> Void)?,
    completion: @escaping @MainActor @Sendable (Result<Data, Error>) -> Void
  ) {
    let request = ImageRequest(url: TiebaNuke.secureURL(url))
    TiebaNuke.pipeline.loadData(
      with: request,
      progress: { completed, total in
        guard total > 0 else { return }
        progress?(min(max(Double(completed) / Double(total), 0), 1))
      },
      completion: { result in
        switch result {
        case .success(let payload):
          completion(.success(payload.data))
        case .failure(let error):
          completion(.failure(error))
        }
      }
    )
  }
}

// MARK: - 会话（JXPhotoBrowserDelegate + 生命周期/事件）

/// 查看器动作（长按菜单与顶栏按钮共用一套）。
/// 原为裸字符串在四个类型间流转（复检 Q3-6）：拼错/新增动作是静默无反应；
/// 类型化后 `perform` 是穷举 switch，新增 case 编译期就能发现漏改。
/// rawValue 只在 Vendor 边界（JXPhotoBrowser 的 cell 回传字符串）用一次。
enum TiebaPhotoBrowserAction {
  case share, save

  @MainActor static func menu(loadOriginal: UIAction, perform: @escaping (Self) -> Void) -> UIMenu {
    UIMenu(children: [
      loadOriginal,
      UIAction(title: "分享图片", image: UIImage(systemName: "square.and.arrow.up")) { _ in perform(.share) },
      UIAction(title: "保存到相册", image: UIImage(systemName: "square.and.arrow.down")) { _ in perform(.save) },
    ])
  }
}
