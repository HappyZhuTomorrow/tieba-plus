// 发帖 / 回帖图片上传通道：将本地 JPEG 文件上传到贴吧图床并返回 pic_id 与像素宽高，
// 供编辑器拼装 `#(pic,<pic_id>,<w>,<h>)` 语法插入正文。
//
// 优先走网页/通用上传通道 `https://uploadphotos.baidu.com/upload/pic`（multipart file +
// BDUSS/STOKEN/BAIDUZID Cookie）；失败时回退 `https://tiebac.baidu.com/c/s/uploadPicture`。
// 两个域名均满足 TiebaHttpClient 的 `*.baidu.com` 白名单与 HTTPS ATS 策略。
import Foundation
import UIKit

struct TiebaUploadedImage: Sendable, Equatable {
  let picId: String
  let width: Int
  let height: Int
  let previewURL: String
  let smallURL: String
  let bigURL: String

  /// 贴吧客户端协议内联图片标记（发帖 / 回帖用）。
  var inlineMarkup: String {
    "#(pic,\(picId),\(max(width, 1)),\(max(height, 1)))"
  }
}

enum TiebaImageUploadAPI {
  static func upload(fileUri: String, forumId: String) async throws -> TiebaUploadedImage {
    let tbs = try await TiebaSession.requireTbs()
    let localDimensions = imagePixelSize(fileUri: fileUri)
    do {
      return try await uploadViaWebEndpoint(
        fileUri: fileUri,
        forumId: forumId,
        tbs: tbs,
        fallbackSize: localDimensions
      )
    } catch let webError {
      if let fallback = try? await uploadViaClientEndpoint(
        fileUri: fileUri,
        forumId: forumId,
        tbs: tbs,
        fallbackSize: localDimensions
      ) {
        return fallback
      }
      throw webError
    }
  }

  private static func uploadViaWebEndpoint(
    fileUri: String,
    forumId: String,
    tbs: String,
    fallbackSize: (width: Int, height: Int)
  ) async throws -> TiebaUploadedImage {
    var components = URLComponents()
    components.scheme = "https"
    components.host = "uploadphotos.baidu.com"
    components.path = "/upload/pic"
    var queryItems = [
      URLQueryItem(name: "tbs", value: tbs),
      URLQueryItem(name: "save_yun_album", value: "1"),
    ]
    if !forumId.isEmpty {
      queryItems.append(URLQueryItem(name: "fid", value: forumId))
    }
    components.queryItems = queryItems
    guard let urlString = components.url?.absoluteString else {
      throw TiebaWriteAPIError.invalidResponse
    }

    let response = try await TiebaHttpClient.shared.send(
      urlString: urlString,
      method: "POST",
      headers: uploadHeaders(referer: "https://tieba.baidu.com/"),
      body: nil,
      formParts: [
        TiebaHttpFormPart(
          name: "file",
          value: nil,
          fileUri: fileUri,
          fileName: "image.jpg",
          mimeType: "image/jpeg"
        )
      ],
      requestId: "native-upload-pic-\(UUID().uuidString)",
      timeoutMs: 60000
    )
    guard (200..<300).contains(response.status) else {
      throw TiebaForumAPIError.http(response.status)
    }
    return try parseUploadResponse(response.bodyData, fallbackSize: fallbackSize)
  }

  private static func uploadViaClientEndpoint(
    fileUri: String,
    forumId: String,
    tbs: String,
    fallbackSize: (width: Int, height: Int)
  ) async throws -> TiebaUploadedImage {
    let snapshot = TiebaBackgroundSnapshot.shared
    var textFields: [String: String] = [
      "BDUSS": snapshot.bduss,
      "tbs": tbs,
      "_client_type": "2",
      "_client_version": "22.15.1.0",
    ]
    if !forumId.isEmpty {
      textFields["fid"] = forumId
    }
    if !snapshot.stoken.isEmpty {
      textFields["stoken"] = snapshot.stoken
    }
    let sign = TiebaSigner.signParams(textFields)

    var parts: [TiebaHttpFormPart] = textFields
      .sorted { $0.key < $1.key }
      .map {
        TiebaHttpFormPart(name: $0.key, value: $0.value, fileUri: nil, fileName: nil, mimeType: nil)
      }
    parts.append(TiebaHttpFormPart(name: "sign", value: sign, fileUri: nil, fileName: nil, mimeType: nil))
    parts.append(
      TiebaHttpFormPart(
        name: "pic",
        value: nil,
        fileUri: fileUri,
        fileName: "image.jpg",
        mimeType: "image/jpeg"
      )
    )

    let response = try await TiebaHttpClient.shared.send(
      urlString: "https://tiebac.baidu.com/c/s/uploadPicture",
      method: "POST",
      headers: uploadHeaders(referer: nil),
      body: nil,
      formParts: parts,
      requestId: "native-upload-client-pic-\(UUID().uuidString)",
      timeoutMs: 60000
    )
    guard (200..<300).contains(response.status) else {
      throw TiebaForumAPIError.http(response.status)
    }
    return try parseUploadResponse(response.bodyData, fallbackSize: fallbackSize)
  }

  private static func uploadHeaders(referer: String?) -> [String: String] {
    let snapshot = TiebaBackgroundSnapshot.shared
    var headers: [String: String] = [
      "User-Agent": "tieba/22.15.1.0",
      "Accept-Language": "zh-CN,zh;q=0.9",
      "Accept": "application/json",
    ]
    if let referer { headers["Referer"] = referer }
    var cookies: [String] = []
    if !snapshot.bduss.isEmpty { cookies.append("BDUSS=\(snapshot.bduss)") }
    if !snapshot.stoken.isEmpty { cookies.append("STOKEN=\(snapshot.stoken)") }
    let baiduid = TiebaSocialAPI.effectiveBaiduId(from: snapshot)
    if !baiduid.isEmpty { cookies.append("BAIDUID=\(baiduid)") }
    let validZid = TiebaSocialAPI.effectiveZid(from: snapshot)
    if !validZid.isEmpty { cookies.append("BAIDUZID=\(validZid)") }
    if !cookies.isEmpty { headers["Cookie"] = cookies.joined(separator: "; ") }
    return headers
  }

  private static func parseUploadResponse(
    _ data: Data,
    fallbackSize: (width: Int, height: Int)
  ) throws -> TiebaUploadedImage {
    guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
      throw TiebaWriteAPIError.invalidResponse
    }
    let errNo = TiebaJSON.int(object, "err_no", "errno", "error_code") ?? 0
    if errNo != 0 {
      let msg = TiebaJSON.string(object, "err_msg", "error_msg", "errmsg", "msg") ?? "图片上传失败（\(errNo)）"
      throw TiebaWriteAPIError.api(code: Int32(errNo), message: msg)
    }
    let info = (object["info"] as? [String: Any])
      ?? (object["data"] as? [String: Any])
      ?? object
    let picId = TiebaJSON.string(info, "pic_id_encode", "pic_id", "picId")
      ?? TiebaJSON.string(object, "pic_id_encode", "pic_id")
      ?? ""
    let directBig = TiebaJSON.string(info, "fullpic_url", "big_pic", "origin_src", "pic_water", "pic_url")
      ?? TiebaJSON.string(object, "fullpic_url", "pic_water", "pic_url")
      ?? ""
    guard !picId.isEmpty || !directBig.isEmpty else {
      let msg = TiebaJSON.string(object, "err_msg", "error_msg", "msg") ?? "图片上传未返回 pic_id"
      throw TiebaWriteAPIError.api(code: -1, message: msg)
    }
    let width = TiebaJSON.int(info, "fullpic_width", "width", "pic_width") ?? fallbackSize.width
    let height = TiebaJSON.int(info, "fullpic_height", "height", "pic_height") ?? fallbackSize.height
    let fallbackCDN = picId.isEmpty ? directBig : "https://imgsa.baidu.com/forum/pic/item/\(picId).jpg"
    let bigRaw = directBig.isEmpty ? fallbackCDN : directBig
    let smallRaw = TiebaJSON.string(info, "pic_water", "small_pic", "pic_url", "fullpic_url") ?? bigRaw
    let bigURL = TiebaViewModelMapper.toHttpsImgUrl(bigRaw)
    let smallURL = TiebaViewModelMapper.toHttpsImgUrl(smallRaw)
    return TiebaUploadedImage(
      picId: picId,
      width: max(width, 1),
      height: max(height, 1),
      previewURL: smallURL,
      smallURL: smallURL,
      bigURL: bigURL
    )
  }

  private static func imagePixelSize(fileUri: String) -> (width: Int, height: Int) {
    let url: URL
    if fileUri.hasPrefix("file://"), let parsed = URL(string: fileUri) {
      url = parsed
    } else if fileUri.hasPrefix("file://") {
      url = URL(fileURLWithPath: String(fileUri.dropFirst("file://".count)))
    } else {
      url = URL(fileURLWithPath: fileUri)
    }
    guard let data = try? Data(contentsOf: url), let image = UIImage(data: data) else {
      return (800, 800)
    }
    let width = Int((image.size.width * image.scale).rounded())
    let height = Int((image.size.height * image.scale).rounded())
    return (max(width, 1), max(height, 1))
  }
}
