// 社交域数据访问（原 src/services/api/endpoints/social.ts 的黑名单 / 解除 /
// 屏蔽吧三个调用）。签名 JSON 通道（tiebac + common params + sign + st 参数）
// 与 JS client.ts 的 signed 变体逐参数一致；屏蔽吧优先走 proto（cmd=309692），
// proto 失败或空结果时落 JSON form。
import Foundation
import SwiftProtobuf

/// 写操作触发的风控验证码信息（回帖 / 发帖通用）。
/// 字段与类型含义对齐贴吧官方客户端 NewVcodeActivity：
/// - type "4"：九宫格点选验证（`https://tieba.baidu.com/mo/q/captcha` + `objc:jsChangeVcode` / `objc:jsSubmit`）
/// - type "5"：滑块拖动验证（`https://tieba.baidu.com/n/captcha-drag` + `objc:loadReady` / `objc:jsChangePosition`）
/// - type "6"：AI 网页验证（直接加载 `picURL` + `objc:jsAiCodeBack`）
/// - 其他：传统图形字符验证码（展示 `picURL` 手动输入）
struct TiebaWriteCaptchaChallenge: Sendable, Equatable {
  static let clickCaptchaPageURL = "https://tieba.baidu.com/mo/q/captcha"
  static let dragCaptchaPageURL = "https://tieba.baidu.com/n/captcha-drag"

  let md5: String
  let picURL: String
  let type: String
  let textImg: String
  let slideImg: String
  let errorCode: Int32
  let message: String

  var isWebCaptcha: Bool {
    type == "4" || type == "5" || type == "6"
  }

  var webCaptchaPageURL: String {
    switch type {
    case "4": return Self.clickCaptchaPageURL
    case "5": return Self.dragCaptchaPageURL
    default: return picURL
    }
  }
}

/// 写操作专用错误：在通用 API 错误之外显式区分风控验证码挑战。
enum TiebaWriteAPIError: LocalizedError, Sendable {
  case captchaRequired(TiebaWriteCaptchaChallenge)
  case api(code: Int32, message: String)
  case invalidInput(String)
  case invalidResponse

  var errorDescription: String? {
    switch self {
    case .captchaRequired(let challenge):
      return challenge.message.isEmpty ? "触发安全验证，请输入验证码后重试" : challenge.message
    case .api(let code, let message):
      return message.isEmpty ? "操作失败（错误码 \(code)）" : message
    case .invalidInput(let message):
      return message
    case .invalidResponse:
      return "服务端响应解析失败"
    }
  }
}

enum TiebaSocialAPI {
  struct BlacklistUser {
    var uid = ""
    var portrait = ""
    var userName = ""
    var nickName = ""
    /// "FOLLOW,INTERACT,CHAT"（原 perm_list 位转标签）
    var btype = ""

    var displayName: String {
      if !nickName.isEmpty { return nickName }
      if !userName.isEmpty { return userName }
      return uid
    }
  }

  struct DislikeForum {
    var fid = ""
    var fname = ""
    var memberNum = 0
    var postNum = 0
  }

  // MARK: - 云端黑名单

  static func blacklist() async throws -> [BlacklistUser] {
    let body = try await signedPost(path: "/c/u/user/userBlackPage", fields: ["pn": "1"])
    let data = (body["data"] as? [String: Any]) ?? body
    let list = TiebaJSON.list(data, ["user_list", "black_list", "list"])
    return list.map { raw in
      var user = BlacklistUser()
      user.uid = TiebaJSON.string(raw, "id", "uid") ?? ""
      user.portrait = TiebaSimpleRowParser.cleanPortrait(TiebaJSON.string(raw, "portrait") ?? "")
      user.userName = TiebaJSON.string(raw, "name", "user_name") ?? ""
      user.nickName = TiebaJSON.string(raw, "name_show", "nick_name_new", "nickName") ?? ""
      let perm = raw["perm_list"] as? [String: Any]
      var types: [String] = []
      if TiebaJSON.int(perm, "follow") == 1 { types.append("FOLLOW") }
      if TiebaJSON.int(perm, "interact") == 1 { types.append("INTERACT") }
      if TiebaJSON.int(perm, "chat") == 1 { types.append("CHAT") }
      user.btype = types.joined(separator: ",")
      return user
    }
  }

  /// 解除云端黑名单：走新版 Protobuf SetUserBlack（cmd=309697, perm=2）并同步清理旧版 userMuteDel 与本地屏蔽记录。
  static func removeBlacklist(uid: String) async throws {
    try await TiebaProfileAPI.setBlack(uid: uid, black: false)
    _ = try? await signedPost(path: "/c/c/user/userMuteDel", fields: ["mute_user": uid])
    try? TiebaBlockStore.removeUser(uid: uid)
  }

  // MARK: - 资料修改 / 头像上传（原 user.ts profileModify + social.ts uploadPortrait）

  /// 个人信息修改（与 JS profileModify 同字段：intro/sex/nick_name/stoken）。
  static func modifyProfile(intro: String, sex: Int, nickName: String) async throws {
    _ = try await signedPost(
      path: "/c/c/profile/modify",
      fields: [
        "intro": intro,
        "sex": String(sex),
        "nick_name": nickName,
        "stoken": TiebaBackgroundSnapshot.shared.stoken,
      ]
    )
  }

  /// 头像上传（multipart，upload 变体：不加 common/sign，只带 Cookie）。
  static func uploadPortrait(fileUri: String, tbs: String) async throws {
    let snapshot = TiebaBackgroundSnapshot.shared
    var headers: [String: String] = [
      "User-Agent": "tieba/22.6.5.1",
      "Accept-Language": "zh-CN,zh;q=0.9",
      "Accept": "application/json",
      "Charset": "UTF-8",
    ]
    var cookies: [String] = []
    if !snapshot.bduss.isEmpty { cookies.append("BDUSS=\(snapshot.bduss)") }
    if !snapshot.stoken.isEmpty { cookies.append("STOKEN=\(snapshot.stoken)") }
    if !cookies.isEmpty { headers["Cookie"] = cookies.joined(separator: "; ") }
    let response = try await TiebaHttpClient.shared.send(
      urlString: "https://tiebac.baidu.com/c/c/img/portrait",
      method: "POST",
      headers: headers,
      body: nil,
      formParts: [
        TiebaHttpFormPart(
          name: "portrait", value: nil, fileUri: fileUri,
          // mimeType 交给 TiebaHttpClient 按文件名扩展名派生（jpg → image/jpeg）：
          // 手写映射只会在"哪天文件名换了"的时候和真实字节不一致。
          fileName: "portrait.jpg", mimeType: nil
        ),
        TiebaHttpFormPart(name: "tbs", value: tbs, fileUri: nil, fileName: nil, mimeType: nil),
        TiebaHttpFormPart(
          name: "stoken", value: snapshot.stoken, fileUri: nil, fileName: nil, mimeType: nil
        ),
      ],
      requestId: "native-portrait-\(UUID().uuidString)",
      timeoutMs: 60000
    )
    guard (200..<300).contains(response.status) else { throw TiebaForumAPIError.http(response.status) }
    guard let object = try? JSONSerialization.jsonObject(with: response.bodyData) as? [String: Any]
    else { throw TiebaForumAPIError.invalidResponse }
    try assertNoError(object)
  }

  // MARK: - 屏蔽吧

  static func dislikeForums(pn: Int, rn: Int) async throws -> [DislikeForum] {
    if let proto = try? await protoDislikeForums(pn: pn, rn: rn),
      !proto.items.isEmpty || proto.hasMore || proto.curPage != 0
    {
      return proto.items
    }
    let body = try await signedPost(
      path: "/c/u/user/getDislikeList",
      fields: ["pn": String(pn), "rn": String(rn)]
    )
    let data = (body["data"] as? [String: Any]) ?? body
    return TiebaJSON.list(data, ["forum_list", "dislike_list", "list"]).map { raw in
      var forum = DislikeForum()
      forum.fid = TiebaJSON.string(raw, "forumId", "forum_id", "fid") ?? ""
      forum.fname = TiebaJSON.string(raw, "forumName", "forum_name", "fname") ?? ""
      forum.memberNum = TiebaJSON.int(raw, "memberCount", "member_count") ?? 0
      forum.postNum = TiebaJSON.int(raw, "postNum", "post_num") ?? 0
      return forum
    }
  }

  private static func protoDislikeForums(
    pn: Int,
    rn: Int
  ) async throws -> (items: [DislikeForum], hasMore: Bool, curPage: Int) {
    let uid = Int64(TiebaBackgroundSnapshot.shared.uid) ?? 0
    let data = try await TiebaForumAPI.protoPost(path: "/c/u/user/getDislikeList", cmd: "309692") { common in
      var request = Tieba_GetDislikeList_GetDislikeListRequestData()
      request.common = common
      request.userID = uid
      request.pn = Int32(pn)
      request.rn = Int32(rn)
      var wrapper = Tieba_GetDislikeList_GetDislikeListRequest()
      wrapper.data = request
      return wrapper
    }
    let response = try Tieba_GetDislikeList_GetDislikeListResponse(serializedBytes: data)
    if response.hasError, response.error.errorCode != 0 {
      throw TiebaForumAPIError.api(code: response.error.errorCode, message: response.error.errorMsg)
    }
    guard response.hasData else { return ([], false, 0) }
    let items = response.data.forumList.map { raw -> DislikeForum in
      var forum = DislikeForum()
      forum.fid = String(raw.forumID)
      forum.fname = raw.forumName
      forum.memberNum = Int(raw.memberCount)
      forum.postNum = Int(raw.postNum)
      return forum
    }
    return (items, response.data.hasMore_p == 1, Int(response.data.curPage))
  }

  // MARK: - 签名 JSON 通道

  /// 签名 JSON 通道（tiebac）。非 private：TiebaFeedAPI 的不感兴趣上报复用同一份
  /// common params / sign / st 参数（与 JS 的 apiPost 签名链同值）。
  static func signedPost(path: String, fields: [String: String]) async throws -> [String: Any] {
    var params = commonParams()
    params.merge(stParams()) { _, new in new }
    params.merge(fields) { _, new in new }
    params["sign"] = TiebaSigner.signParams(params)
    let body = TiebaRoutePath.formBody(params)

    let snapshot = TiebaBackgroundSnapshot.shared
    let validZid = effectiveZid(from: snapshot)
    let baiduid = effectiveBaiduId(from: snapshot)
    var headers: [String: String] = [
      "User-Agent": "tieba/22.6.5.1",
      "Accept-Language": "zh-CN,zh;q=0.9",
      "Accept": "application/json",
      "Charset": "UTF-8",
      "Content-Type": "application/x-www-form-urlencoded",
      "force_login": "true",
    ]
    if !snapshot.uid.isEmpty { headers["client_user_token"] = snapshot.uid }
    var cookies: [String] = []
    if !snapshot.bduss.isEmpty { cookies.append("BDUSS=\(snapshot.bduss)") }
    if !snapshot.stoken.isEmpty { cookies.append("STOKEN=\(snapshot.stoken)") }
    if !baiduid.isEmpty { cookies.append("BAIDUID=\(baiduid)") }
    if !validZid.isEmpty { cookies.append("BAIDUZID=\(validZid)") }
    if !cookies.isEmpty { headers["Cookie"] = cookies.joined(separator: "; ") }

    let response = try await TiebaHttpClient.shared.send(
      urlString: "https://tiebac.baidu.com\(path)",
      method: "POST",
      headers: headers,
      body: body,
      formParts: [],
      requestId: "native-social-\(UUID().uuidString)",
      timeoutMs: 15000
    )
    guard (200..<300).contains(response.status) else { throw TiebaForumAPIError.http(response.status) }
    guard let object = try? JSONSerialization.jsonObject(with: response.bodyData) as? [String: Any]
    else { throw TiebaForumAPIError.invalidResponse }
    try assertNoError(object)
    return object
  }

  /// 写操作签名 Protobuf 通道（回帖 cmd=309731 / 发帖 cmd=309730）：
  /// 对齐官方客户端 / TiebaLite `OFFICIAL_PROTOBUF_TIEBA_POST_API`（版本 12.35.1.0）：
  /// multipart 表单字段带完整 commonParams（不含 `_os_version`）+ stParams + MD5 `sign`，
  /// 最后一个部件为 `name="data"; filename="file"` 承载序列化的 Protobuf 请求。
  static func signedProtoPost<R: SwiftProtobuf.Message>(
    path: String,
    cmd: String,
    tbs: String,
    timeoutMs: Double = 20000,
    makeRequest: (Tieba_CommonRequest) -> R
  ) async throws -> Data {
    guard let url = URL(string: "https://tiebac.baidu.com\(path)?cmd=\(cmd)") else {
      throw TiebaForumAPIError.invalidURL
    }
    let version = "12.35.1.0"
    let snapshot = TiebaBackgroundSnapshot.shared
    let cuid = TiebaForumAPI.cuidValue()
    let validZid = effectiveZid(from: snapshot)
    let baiduid = effectiveBaiduId(from: snapshot)

    var fields = commonParams(clientVersion: version, includeOsVersion: false)
    fields.merge(stParams()) { _, new in new }
    // SortAndSignInterceptor 要求非文件部件按 key 字典序排列后再拼 sign。
    let sortedFields: [[String]] = fields
      .sorted { $0.key < $1.key }
      .map { [$0.key, $0.value] }

    let userAgent =
      "Mozilla/5.0 (Linux; Android 10; K) AppleWebKit/537.36 (KHTML, like Gecko) Version/4.0 Chrome/135.0.0.0 Mobile Safari/537.36 tieba/\(version)"
    var cookieParts: [String] = []
    if !snapshot.bduss.isEmpty { cookieParts.append("BDUSS=\(snapshot.bduss)") }
    if !snapshot.stoken.isEmpty { cookieParts.append("STOKEN=\(snapshot.stoken)") }
    if !validZid.isEmpty { cookieParts.append("BAIDUZID=\(validZid)") }
    cookieParts.append("ka=open")
    cookieParts.append("CUID=\(cuid)")
    cookieParts.append("TBBRAND=SM-G9910")
    if !baiduid.isEmpty { cookieParts.append("BAIDUID=\(baiduid)") }

    var headers: [String: String] = [
      "User-Agent": userAgent,
      "Accept-Language": "zh-CN,zh;q=0.9",
      "x_bd_data_type": "protobuf",
      "Charset": "UTF-8",
      "Cookie": cookieParts.joined(separator: "; "),
      "cuid": cuid,
      "cuid_galaxy2": cuid,
      "cuid_gid": "",
      "c3_aid": cuid,
    ]
    if !snapshot.uid.isEmpty { headers["client_user_token"] = snapshot.uid }

    var common = TiebaForumAPI.commonRequest(clientVersion: version)
    common.tbs = tbs
    common.zID = validZid
    common.applist = ""
    common.deviceScore = "50"
    common.userAgent = userAgent
    let protoData = try makeRequest(common).serializedData()

    return try await TiebaNativeClient.shared.postProto(
      urlString: url.absoluteString,
      headers: headers,
      formFields: sortedFields,
      protoData: protoData,
      skipSign: false,
      requestId: "native-write-proto-\(UUID().uuidString)",
      timeout: max(1, timeoutMs / 1000)
    )
  }

  /// 写操作签名 JSON 通道（投票等无 Protobuf 端点的写操作）：在校验通用错误码前先识别
  /// 百度贴吧 `need_vcode` / `vcode_md5` 验证码挑战，透出结构化错误给编辑器 UI 承接。
  static func signedPostWrite(
    path: String,
    fields: [String: String],
    timeoutMs: Double = 20000
  ) async throws -> [String: Any] {
    var params = commonParams()
    params.merge(stParams()) { _, new in new }
    params.merge(fields) { _, new in new }
    params["sign"] = TiebaSigner.signParams(params)
    let body = TiebaRoutePath.formBody(params)

    let snapshot = TiebaBackgroundSnapshot.shared
    let validZid = effectiveZid(from: snapshot)
    let baiduid = effectiveBaiduId(from: snapshot)
    var headers: [String: String] = [
      "User-Agent": "tieba/22.6.5.1",
      "Accept-Language": "zh-CN,zh;q=0.9",
      "Accept": "application/json",
      "Charset": "UTF-8",
      "Content-Type": "application/x-www-form-urlencoded",
      "force_login": "true",
    ]
    if !snapshot.uid.isEmpty { headers["client_user_token"] = snapshot.uid }
    var cookies: [String] = []
    if !snapshot.bduss.isEmpty { cookies.append("BDUSS=\(snapshot.bduss)") }
    if !snapshot.stoken.isEmpty { cookies.append("STOKEN=\(snapshot.stoken)") }
    if !baiduid.isEmpty { cookies.append("BAIDUID=\(baiduid)") }
    if !validZid.isEmpty { cookies.append("BAIDUZID=\(validZid)") }
    if !cookies.isEmpty { headers["Cookie"] = cookies.joined(separator: "; ") }

    let response = try await TiebaHttpClient.shared.send(
      urlString: "https://tiebac.baidu.com\(path)",
      method: "POST",
      headers: headers,
      body: body,
      formParts: [],
      requestId: "native-write-\(UUID().uuidString)",
      timeoutMs: timeoutMs
    )
    guard (200..<300).contains(response.status) else { throw TiebaForumAPIError.http(response.status) }
    guard let object = try? JSONSerialization.jsonObject(with: response.bodyData) as? [String: Any]
    else { throw TiebaWriteAPIError.invalidResponse }
    try assertWriteSuccess(object)
    return object
  }

  /// 过滤掉历史登录把 `BAIDUID`（含 `:FG=`）误写入 `zid` 的脏值，只返回合法 `BAIDUZID`。
  static func effectiveZid(from snapshot: TiebaBackgroundSnapshot = .shared) -> String {
    let raw = snapshot.zid.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !raw.isEmpty, !raw.contains(":FG="), !raw.contains("=") else { return "" }
    return raw
  }

  /// 从会话 Cookie（或旧版误存到 zid 的值）中提取真实 `BAIDUID`。
  static func effectiveBaiduId(from snapshot: TiebaBackgroundSnapshot = .shared) -> String {
    if let fromCookie = extractCookieValue(named: "BAIDUID", from: snapshot.cookie), !fromCookie.isEmpty {
      return fromCookie
    }
    let legacyZid = snapshot.zid.trimmingCharacters(in: .whitespacesAndNewlines)
    if legacyZid.contains(":FG=") {
      return legacyZid
    }
    return ""
  }

  private static func extractCookieValue(named target: String, from cookieString: String) -> String? {
    guard !cookieString.isEmpty else { return nil }
    let targetUpper = target.uppercased()
    for part in cookieString.split(separator: ";") {
      guard let eq = part.firstIndex(of: "=") else { continue }
      let name = part[..<eq].trimmingCharacters(in: .whitespaces).uppercased()
      if name == targetUpper {
        let value = part[part.index(after: eq)...].trimmingCharacters(in: .whitespaces)
        if !value.isEmpty { return value }
      }
    }
    return nil
  }

  /// 原 JS buildCommonParams（_client_version 默认 22.6.5.1；写操作 Protobuf 通道传 12.35.1.0）。
  private static func commonParams(
    clientVersion: String = "22.6.5.1",
    includeOsVersion: Bool = true
  ) -> [String: String] {
    let now = Int(Date().timeIntervalSince1970 * 1000)
    let snapshot = TiebaBackgroundSnapshot.shared
    let clientId = TiebaForumAPI.clientIdValue()
    let cuid = TiebaForumAPI.cuidValue()
    let validZid = effectiveZid(from: snapshot)
    let baiduid = effectiveBaiduId(from: snapshot)
    var params: [String: String] = [
      "BDUSS": snapshot.bduss,
      "_client_id": clientId,
      "_client_type": "2",
      "model": "SM-G9910",
      "net_type": "1",
      "_phone_imei": clientId,
      "timestamp": String(now),
      "active_timestamp": String(now),
      "android_id": "",
      "baiduid": baiduid,
      "brand": "samsung",
      "c3_aid": cuid,
      "cmode": "1",
      "cuid": cuid,
      "cuid_galaxy2": cuid,
      "cuid_gid": "",
      "event_day": TiebaForumAPI.eventDay(),
      "extra": "",
      "first_install_time": String(now - 86_400_000 * 30),
      "framework_ver": "3340042",
      "from": "tieba",
      "is_teenager": "0",
      "last_update_time": String(now - 86_400_000),
      "mac": "02:00:00:00:00:00",
      "oaid": "{\"id\":\"\",\"oaid\":\"\",\"aaid\":\"\",\"vaid\":\"\"}",
      "sample_id": clientId,
      "sdk_ver": "2.34.0",
      "start_scheme": "",
      "start_type": "1",
      "naws_game_ver": "1038000",
      "_client_version": clientVersion,
      "personalized_rec_switch": "1",
      "z_id": validZid,
      "device_score": "50",
    ]
    if includeOsVersion { params["_os_version"] = "31" }
    if !snapshot.stoken.isEmpty { params["stoken"] = snapshot.stoken }
    return params
  }

  /// 原 JS buildStParams：100..850 的随机 stTime（100..120 段全空）。
  private static func stParams() -> [String: String] {
    let number = Int.random(in: 100...850)
    if number <= 120 { return ["stErrorNums": "0"] }
    return [
      "stErrorNums": "1",
      "stMethod": "1",
      "stMode": "1",
      "stTimesNum": "1",
      "stTime": String(number),
      "stSize": String(Int((Double.random(in: 0.4...8.4) * Double(number)).rounded())),
    ]
  }

  /// 原 JS getTiebaError：proto error.error_code / error_code|errno|err_code，以及
  /// 顶层 code（0/1 视为成功）。
  private static func assertNoError(_ object: [String: Any]) throws {
    let protoError = object["error"] as? [String: Any]
    let code = TiebaJSON.int(protoError, "error_code", "errorCode", "errorno")
      ?? TiebaJSON.int(object, "error_code", "errno", "err_code", "errorno")
      ?? 0
    if code != 0 {
      let message = TiebaJSON.string(object, "error_msg", "errmsg", "msg", "usermsg")
        ?? TiebaJSON.string(protoError, "error_msg", "errorMsg", "user_msg", "usermsg")
        ?? "API error: \(code)"
      throw TiebaForumAPIError.api(code: Int32(code), message: message)
    }
    if let raw = TiebaJSON.int(object, "code"), raw != 0, raw != 1 {
      throw TiebaForumAPIError.api(code: Int32(raw), message: TiebaJSON.string(object, "message", "msg") ?? "API returned code: \(raw)")
    }
  }

  private static func assertWriteSuccess(_ object: [String: Any]) throws {
    let info = object["info"] as? [String: Any]
    let anti = object["anti"] as? [String: Any]
    let data = object["data"] as? [String: Any]
    let vcodeContainers = [info, anti, data, object].compactMap { $0 }

    var needVcode = false
    var vcodeMD5 = ""
    var vcodePicURL = ""
    var vcodeType = ""
    var textImg = ""
    var slideImg = ""
    for container in vcodeContainers {
      if TiebaJSON.int(container, "need_vcode", "needVcode") == 1 {
        needVcode = true
      }
      if vcodeMD5.isEmpty {
        vcodeMD5 = TiebaJSON.string(container, "vcode_md5", "vcodeMd5") ?? ""
      }
      if vcodePicURL.isEmpty {
        vcodePicURL = TiebaJSON.string(container, "vcode_pic_url", "vcodePicUrl", "vcode_url") ?? ""
      }
      if vcodeType.isEmpty {
        vcodeType = TiebaJSON.string(container, "vcode_type", "vcodeType") ?? ""
      }
      if let extra = container["vcode_extra"] as? [String: Any] {
        if textImg.isEmpty { textImg = TiebaJSON.string(extra, "textimg") ?? "" }
        if slideImg.isEmpty { slideImg = TiebaJSON.string(extra, "slideimg") ?? "" }
      }
    }

    let protoError = object["error"] as? [String: Any]
    let code = TiebaJSON.int(protoError, "error_code", "errorCode")
      ?? TiebaJSON.int(object, "error_code", "errno", "err_code")
      ?? 0
    let message = TiebaJSON.string(object, "error_msg", "msg", "errmsg")
      ?? TiebaJSON.string(protoError, "error_msg", "errorMsg")
      ?? ""

    if (needVcode || code == 5 || code == 6) && (!vcodeMD5.isEmpty || !vcodePicURL.isEmpty) {
      throw TiebaWriteAPIError.captchaRequired(
        TiebaWriteCaptchaChallenge(
          md5: vcodeMD5,
          picURL: TiebaViewModelMapper.toHttpsImgUrl(vcodePicURL),
          type: vcodeType,
          textImg: TiebaViewModelMapper.toHttpsImgUrl(textImg),
          slideImg: TiebaViewModelMapper.toHttpsImgUrl(slideImg),
          errorCode: Int32(code),
          message: message
        )
      )
    }
    if code != 0 {
      throw TiebaWriteAPIError.api(code: Int32(code), message: message)
    }
    if let raw = TiebaJSON.int(object, "code"), raw != 0, raw != 1 {
      throw TiebaWriteAPIError.api(
        code: Int32(raw),
        message: TiebaJSON.string(object, "message", "msg") ?? "操作失败（错误码 \(raw)）"
      )
    }
  }
}
