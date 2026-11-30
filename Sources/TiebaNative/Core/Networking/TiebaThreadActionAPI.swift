// 帖级写操作（原 src/services/api/endpoints/thread.ts 的 agree 等）：签名表单 POST，
// 传输统一走 TiebaSocialAPI.signedPost（同一份 common params + st 参数 + sign + 头，
// 参数/头/签名与 JS signed 变体逐项对齐；op_type 与 RN 语义相反：RN 1=赞 → 服务端 0）。
import Foundation

enum TiebaThreadActionAPI {
  /// 点赞/取消（obj_type=3 帖级，post_id 用首楼 id；obj_type=1 楼级，post_id 用楼层 id）。
  /// 服务端 op_type 与 UI 语义相反：赞 = 0、取消 = 1（与 JS agree 同翻转）。
  static func setAgree(threadId: String, postId: String, agree: Bool, objType: Int = 3) async throws {
    guard !threadId.isEmpty, !postId.isEmpty else { throw TiebaForumAPIError.invalidResponse }
    let snapshot = TiebaBackgroundSnapshot.shared
    func send(tbs: String) async throws {
      var fields: [String: String] = [
        "thread_id": threadId,
        "post_id": postId,
        "agree_type": "2",
        "obj_type": String(objType),
        "op_type": agree ? "0" : "1",
        "tbs": tbs,
      ]
      if !snapshot.stoken.isEmpty { fields["stoken"] = snapshot.stoken }
      _ = try await TiebaSocialAPI.signedPost(path: "/c/c/agree/opAgree", fields: fields)
    }
    let tbs = try await TiebaSession.requireTbs()
    do {
      try await send(tbs: tbs)
    } catch TiebaForumAPIError.api(let code, let message) where shouldRetryWithFreshTbs(code: code, message: message) {
      if let refreshed = try? await TiebaSession.refreshTbs(), !refreshed.isEmpty, refreshed != tbs {
        try await send(tbs: refreshed)
      } else {
        throw TiebaForumAPIError.api(code: code, message: message)
      }
    }
  }

  /// 解析帖级写操作（点赞/收藏）真正的首楼 post id。
  ///
  /// 服务端帖级接口（obj_type=3）要求 `post_id` 是**首楼的 post id**，不是帖子 id：
  /// 拿帖子 id 顶上会回"该楼层不存在"。但推荐流/列表卡的 ThreadInfo 不回
  /// first_post_id(40)，映射层又不做兜底——卡片的 firstPostId 基本恒为空，
  /// 旧实现用帖子 id 兜底，点赞就 100% 失败（issue #13：分享按钮右侧红心；
  /// 帖子页底栏之所以成功，是因为 mainPost.id 就是真首楼 pid）。
  ///
  /// 这里按需拉一次帖子第 1 页，从 floor == 1 的楼里取 pid。`known` 不是真首楼 pid
  /// （空/"0"/等于帖子 id）时一律视为缺失。帖子页数据本身走 TiebaPageCache（SWR），
  /// 已经打开过的帖子直接命中缓存，不会重复请求。
  static func resolveThreadFirstPostId(threadId: String, known: String = "") async -> String? {
    guard !threadId.isEmpty else { return nil }
    if isUsableFirstFloorPostId(known, threadId: threadId) { return known }
    guard let page = try? await TiebaThreadAPI.page(
      threadId: threadId,
      page: 1,
      postId: nil,
      seeLz: false,
      sort: .asc
    ) else { return nil }
    if let first = page.posts.first(where: { $0.floor == 1 })?.id,
       isUsableFirstFloorPostId(first, threadId: threadId) {
      return first
    }
    if let fromThread = page.thread?.firstPostId,
       isUsableFirstFloorPostId(fromThread, threadId: threadId) {
      return fromThread
    }
    return nil
  }

  /// 真首楼 pid 判据：非空、非 "0"、且不等于帖子 id（等于帖子 id 说明是映射层兜底值）。
  private static func isUsableFirstFloorPostId(_ value: String, threadId: String) -> Bool {
    !value.isEmpty && value != "0" && value != threadId
  }

  /// 收藏 / 取消收藏（原 JS addStore / removeStore；fid=null 与 user_id 逐字段一致）。
  /// addstore 带 tbs（Kotlin 权威 `(data, tbs, stoken)`；JS 期漏了它，其注释自陈的
  /// "伪成功"即缺 tbs 的表现）。tbs 缺失一律走续期，见 requireTbs 的说明。
  /// stoken 两个分支都带（Kotlin 两个接口都有该 @Field）；非 stoken 用户本来就没有，
  /// 缺失即不带，不阻断。
  static func setStore(threadId: String, firstPostId: String, store: Bool) async throws {
    guard !threadId.isEmpty else { throw TiebaForumAPIError.invalidResponse }
    let snapshot = TiebaBackgroundSnapshot.shared
    let tbs = try await TiebaSession.requireTbs()
    if store {
      let data = "[{\"tid\":\"\(threadId)\",\"pid\":\"\(firstPostId.isEmpty ? "0" : firstPostId)\",\"status\":1}]"
      var fields = ["data": data, "tbs": tbs]
      if !snapshot.stoken.isEmpty { fields["stoken"] = snapshot.stoken }
      _ = try await TiebaSocialAPI.signedPost(path: "/c/c/post/addstore", fields: fields)
    } else {
      var fields = ["tid": threadId, "fid": "null", "tbs": tbs, "user_id": snapshot.uid]
      if !snapshot.stoken.isEmpty { fields["stoken"] = snapshot.stoken }
      _ = try await TiebaSocialAPI.signedPost(path: "/c/c/post/rmstore", fields: fields)
    }
  }

  /// 删除帖子（postId 空）或楼层（isfloor=1）。
  static func delete(
    threadId: String,
    forumId: String,
    forumName: String,
    postId: String?
  ) async throws {
    let tbs = try await TiebaSession.requireTbs()
    if let postId, !postId.isEmpty {
      _ = try await TiebaSocialAPI.signedPost(path: "/c/c/bawu/delpost", fields: [
        "fid": forumId, "word": forumName, "z": threadId, "pid": postId,
        "isfloor": "1", "src": "1", "is_vipdel": "0", "delete_my_post": "1",
        "tbs": tbs,
      ])
    } else {
      _ = try await TiebaSocialAPI.signedPost(path: "/c/c/bawu/delthread", fields: [
        "fid": forumId, "word": forumName, "z": threadId,
        "src": "1", "is_vipdel": "0", "delete_my_thread": "1", "tbs": tbs,
      ])
    }
  }

  /// 删除楼中楼回复（原 JS delPost 的 isfloor=false：subpost 不是楼层）。
  static func deleteReply(
    threadId: String,
    forumId: String,
    forumName: String,
    postId: String
  ) async throws {
    guard !threadId.isEmpty, !postId.isEmpty else { throw TiebaForumAPIError.invalidResponse }
    _ = try await TiebaSocialAPI.signedPost(path: "/c/c/bawu/delpost", fields: [
      "fid": forumId, "word": forumName, "z": threadId, "pid": postId,
      "isfloor": "0", "src": "1", "is_vipdel": "0", "delete_my_post": "1",
      "tbs": try await TiebaSession.requireTbs(),
    ])
  }

  // MARK: - 回复 / 楼中楼 / 发帖 / 投票

  struct ReplyResult: Sendable {
    var postId = ""
    var threadId = ""
  }

  struct NewThreadResult: Sendable {
    var threadId = ""
    var postId = ""
  }

  /// 发表回复（主贴回复 / 楼层回复 / 楼中楼回复）：`POST /c/c/post/add?cmd=309731&format=protobuf`。
  /// - `quotePostId` 为空时回复主题贴；非空时作为目标楼层 `quote_id` / `repostid`。
  /// - 回复指定楼中楼时传入 `replySubPostId`（写入 `sub_post_id`）与 `replyUserName`。
  static func addPost(
    forumId: String,
    forumName: String,
    threadId: String,
    content: String,
    quotePostId: String? = nil,
    replySubPostId: String? = nil,
    replyUserName: String? = nil,
    floorNumber: Int? = nil,
    vcode: String? = nil,
    vcodeMD5: String? = nil,
    vcodeType: String? = nil
  ) async throws -> ReplyResult {
    let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else {
      throw TiebaWriteAPIError.invalidInput("回复内容不能为空")
    }
    let cleanForumName = forumName.hasSuffix("吧") ? String(forumName.dropLast()) : forumName
    guard !threadId.isEmpty, !cleanForumName.isEmpty else {
      throw TiebaWriteAPIError.invalidInput("缺少帖子或贴吧信息")
    }

    var resolvedForumId = forumId
    if resolvedForumId.isEmpty {
      if let page = try? await TiebaThreadAPI.page(
        threadId: threadId, page: 1, postId: nil, seeLz: false, sort: .asc
      ), let fid = page.thread?.forumId, !fid.isEmpty {
        resolvedForumId = fid
      }
    }
    guard !resolvedForumId.isEmpty else {
      throw TiebaWriteAPIError.invalidInput("缺少贴吧 ID，请刷新帖子后重试")
    }

    var finalContent = trimmed
    if let targetName = replyUserName?.trimmingCharacters(in: .whitespacesAndNewlines),
       !targetName.isEmpty,
       !finalContent.hasPrefix("回复 \(targetName)")
    {
      finalContent = "回复 \(targetName) :\(finalContent)"
    }

    let nameShow = TiebaSession.currentAccount()?.displayName ?? ""
    let cleanQuoteId = (quotePostId?.isEmpty == false) ? quotePostId : nil
    let cleanSubPostId = (replySubPostId?.isEmpty == false) ? replySubPostId : nil
    let isThreadReply = cleanQuoteId == nil

    func sendOnce(tbs: String) async throws -> Tieba_Write_AddPostResponse {
      let data = try await TiebaSocialAPI.signedProtoPost(
        path: "/c/c/post/add",
        cmd: "309731&format=protobuf",
        tbs: tbs
      ) { common in
        var payload = Tieba_Write_AddPostRequestData()
        payload.common = common
        payload.tbs = tbs
        payload.anonymous = "1"
        payload.barrageTime = isThreadReply ? "0" : nil
        payload.canNoForum = "0"
        payload.content = finalContent
        payload.entranceType = "0"
        payload.fid = resolvedForumId
        payload.floorNum = (floorNumber ?? 0) > 0 ? String(floorNumber ?? 0) : "0"
        payload.kw = cleanForumName
        payload.isAd = "0"
        payload.isAddition = "0"
        payload.isBarrage = "0"
        payload.isFeedback = "0"
        payload.isGiftpost = "0"
        payload.isPictxt = "0"
        payload.isShowBless = 0
        payload.isTwzhiboThread = "0"
        payload.nameShow = nameShow
        payload.newVcode = "1"
        if isThreadReply {
          payload.postFrom = "13"
          payload.vFid = ""
          payload.vFname = ""
        } else if cleanSubPostId == nil {
          payload.postFrom = "0"
        }
        payload.quoteID = cleanQuoteId
        payload.repostid = cleanQuoteId
        payload.subPostID = cleanSubPostId
        payload.showCustomFigure = 0
        payload.takephotoNum = "0"
        payload.tid = threadId
        payload.vcode = vcode ?? ""
        payload.vcodeMd5 = vcodeMD5 ?? ""
        payload.vcodeType = vcodeType ?? ""
        payload.vcodeTag = "12"

        var wrapper = Tieba_Write_AddPostRequest()
        wrapper.data = payload
        return wrapper
      }
      return try Tieba_Write_AddPostResponse(serializedBytes: data)
    }

    var tbs = try await TiebaSession.requireTbs()
    var response = try await sendOnce(tbs: tbs)
    if let err = response.error, shouldRetryWithFreshTbs(code: err.errorCode, message: err.errorMsg) {
      if let refreshed = try? await TiebaSession.refreshTbs(), !refreshed.isEmpty, refreshed != tbs {
        tbs = refreshed
        response = try await sendOnce(tbs: tbs)
      }
    }

    try validateProtoWriteResponse(
      error: response.error,
      info: response.data?.info,
      anti: response.data?.anti
    )

    let pid = response.data?.pid ?? ""
    let tid = (response.data?.tid.isEmpty == false) ? response.data!.tid : threadId
    return ReplyResult(postId: pid, threadId: tid)
  }

  /// 发表新主题贴：`POST /c/c/thread/add?cmd=309730&format=protobuf`。
  static func addThread(
    forumId: String,
    forumName: String,
    title: String,
    content: String,
    vcode: String? = nil,
    vcodeMD5: String? = nil,
    vcodeType: String? = nil
  ) async throws -> NewThreadResult {
    let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
    let trimmedContent = content.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmedTitle.isEmpty || !trimmedContent.isEmpty else {
      throw TiebaWriteAPIError.invalidInput("请输入标题或正文内容")
    }
    let cleanForumName = forumName.hasSuffix("吧") ? String(forumName.dropLast()) : forumName
    guard !forumId.isEmpty, !cleanForumName.isEmpty else {
      throw TiebaWriteAPIError.invalidInput("缺少贴吧信息，请刷新吧页后重试")
    }

    let nameShow = TiebaSession.currentAccount()?.displayName ?? ""

    func sendOnce(tbs: String) async throws -> Tieba_Write_AddThreadResponse {
      let data = try await TiebaSocialAPI.signedProtoPost(
        path: "/c/c/thread/add",
        cmd: "309730&format=protobuf",
        tbs: tbs
      ) { common in
        var payload = Tieba_Write_AddThreadRequestData()
        payload.common = common
        payload.tbs = tbs
        payload.anonymous = "1"
        payload.canNoForum = "0"
        payload.isFeedback = "0"
        payload.takephotoNum = "0"
        payload.entranceType = "0"
        payload.vcode = vcode ?? ""
        payload.vcodeMd5 = vcodeMD5 ?? ""
        payload.vcodeType = vcodeType ?? ""
        payload.vcodeTag = "12"
        payload.newVcode = "1"
        payload.content = trimmedContent
        payload.fid = forumId
        payload.kw = cleanForumName
        payload.isHide = "0"
        payload.title = trimmedTitle
        payload.isNtitle = trimmedTitle.isEmpty ? "1" : "0"
        payload.isLocation = "0"
        payload.nameShow = nameShow
        payload.isPictxt = "0"
        payload.showCustomFigure = 0
        payload.isShowBless = 0

        var wrapper = Tieba_Write_AddThreadRequest()
        wrapper.data = payload
        return wrapper
      }
      return try Tieba_Write_AddThreadResponse(serializedBytes: data)
    }

    var tbs = try await TiebaSession.requireTbs()
    var response = try await sendOnce(tbs: tbs)
    if let err = response.error, shouldRetryWithFreshTbs(code: err.errorCode, message: err.errorMsg) {
      if let refreshed = try? await TiebaSession.refreshTbs(), !refreshed.isEmpty, refreshed != tbs {
        tbs = refreshed
        response = try await sendOnce(tbs: tbs)
      }
    }

    try validateProtoWriteResponse(
      error: response.error,
      info: response.data?.info,
      anti: nil
    )

    let tid = response.data?.tid ?? ""
    let pid = response.data?.pid ?? ""
    return NewThreadResult(threadId: tid, postId: pid)
  }

  private static func shouldRetryWithFreshTbs(code: Int32, message: String) -> Bool {
    guard code != 0 else { return false }
    if code == 1 { return true }
    let lower = message.lowercased()
    return lower.contains("tbs") || message.contains("校验") || message.contains("刷新")
  }

  /// 校验回帖 / 发帖 Protobuf 响应：错误码 5/6 或 `need_vcode == "1"` 统一转为结构化验证码挑战。
  private static func validateProtoWriteResponse(
    error: Tieba_Error?,
    info: Tieba_Write_PostAntiInfo?,
    anti: Tieba_Write_VcodeInfo?
  ) throws {
    let errorCode = error?.errorCode ?? 0
    let errorMsg = (error?.errorMsg.isEmpty == false ? error?.errorMsg : error?.userMsg) ?? ""

    let md5 = !(info?.vcodeMd5.isEmpty ?? true) ? info!.vcodeMd5 : (anti?.vcodeMd5 ?? "")
    let rawPic = !(info?.vcodePicURL.isEmpty ?? true) ? info!.vcodePicURL : (anti?.vcodePicURL ?? "")
    let vcodeType = !(info?.vcodeType.isEmpty ?? true) ? info!.vcodeType : (anti?.vcodeType ?? "")
    let extra = info?.vcodeExtra ?? anti?.vcodeExtra
    let needVcode = info?.needVcode == "1"

    let isVcodeError = errorCode == 5 || errorCode == 6 || needVcode
    if isVcodeError, (!md5.isEmpty || !rawPic.isEmpty) {
      throw TiebaWriteAPIError.captchaRequired(
        TiebaWriteCaptchaChallenge(
          md5: md5,
          picURL: TiebaViewModelMapper.toHttpsImgUrl(rawPic),
          type: vcodeType,
          textImg: TiebaViewModelMapper.toHttpsImgUrl(extra?.textimg ?? ""),
          slideImg: TiebaViewModelMapper.toHttpsImgUrl(extra?.slideimg ?? ""),
          errorCode: errorCode,
          message: errorMsg
        )
      )
    }

    if errorCode != 0 {
      throw TiebaWriteAPIError.api(code: errorCode, message: errorMsg)
    }
  }

  /// 提交帖子内投票：`POST /c/c/post/addPollPost`。
  static func votePoll(
    threadId: String,
    forumId: String,
    optionIds: [Int32]
  ) async throws {
    let uniqueIds = Array(Set(optionIds)).sorted()
    guard !threadId.isEmpty, !uniqueIds.isEmpty else {
      throw TiebaWriteAPIError.invalidInput("请先选择至少一个投票选项")
    }
    let snapshot = TiebaBackgroundSnapshot.shared
    let tbs = try await TiebaSession.requireTbs()
    let optionsValue = uniqueIds.map(String.init).joined(separator: ",")
    var fields: [String: String] = [
      "thread_id": threadId,
      "options": optionsValue,
      "tbs": tbs,
    ]
    if !forumId.isEmpty { fields["forum_id"] = forumId }
    if !snapshot.stoken.isEmpty { fields["stoken"] = snapshot.stoken }
    _ = try await TiebaSocialAPI.signedPostWrite(path: "/c/c/post/addPollPost", fields: fields)
  }
}
