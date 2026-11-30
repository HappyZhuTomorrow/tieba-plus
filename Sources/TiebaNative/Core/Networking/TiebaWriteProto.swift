// 发帖 / 回帖 Protobuf 协议定义（对应 `/c/c/post/add?cmd=309731&format=protobuf` 与
// `/c/c/thread/add?cmd=309730&format=protobuf`）。
// 字段编号严格对齐官方客户端 / tbclient.protobuf 的 AddPost / AddThread / PostAntiInfo / VcodeExtra。
import Foundation
import SwiftProtobuf

// MARK: - 验证码附加信息

nonisolated struct Tieba_Write_VcodeExtra: SwiftProtobuf.Message, Sendable, Hashable {
  static let protoMessageName: String = "tieba.VcodeExtra"

  var textimg: String = ""
  var slideimg: String = ""
  var endpoint: String = ""
  var successimg: String = ""
  var slideendpoint: String = ""
  var unknownFields = SwiftProtobuf.UnknownStorage()

  init() {}

  mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
    while let fieldNumber = try decoder.nextFieldNumber() {
      switch fieldNumber {
      case 1: try decoder.decodeSingularStringField(value: &self.textimg)
      case 2: try decoder.decodeSingularStringField(value: &self.slideimg)
      case 3: try decoder.decodeSingularStringField(value: &self.endpoint)
      case 4: try decoder.decodeSingularStringField(value: &self.successimg)
      case 5: try decoder.decodeSingularStringField(value: &self.slideendpoint)
      default: break
      }
    }
  }

  func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
    if !textimg.isEmpty { try visitor.visitSingularStringField(value: textimg, fieldNumber: 1) }
    if !slideimg.isEmpty { try visitor.visitSingularStringField(value: slideimg, fieldNumber: 2) }
    if !endpoint.isEmpty { try visitor.visitSingularStringField(value: endpoint, fieldNumber: 3) }
    if !successimg.isEmpty { try visitor.visitSingularStringField(value: successimg, fieldNumber: 4) }
    if !slideendpoint.isEmpty { try visitor.visitSingularStringField(value: slideendpoint, fieldNumber: 5) }
    try unknownFields.traverse(visitor: &visitor)
  }

  func isEqualTo(message: any SwiftProtobuf.Message) -> Bool {
    guard let other = message as? Self else { return false }
    return self == other
  }
}

nonisolated struct Tieba_Write_VcodeInfo: SwiftProtobuf.Message, Sendable, Hashable {
  static let protoMessageName: String = "tieba.VcodeInfo"

  var vcodeMd5: String = ""
  var vcodePicURL: String = ""
  var vcodeType: String = ""
  var vcodeExtra: Tieba_Write_VcodeExtra? = nil
  var unknownFields = SwiftProtobuf.UnknownStorage()

  init() {}

  mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
    while let fieldNumber = try decoder.nextFieldNumber() {
      switch fieldNumber {
      case 1: try decoder.decodeSingularStringField(value: &self.vcodeMd5)
      case 2: try decoder.decodeSingularStringField(value: &self.vcodePicURL)
      case 3: try decoder.decodeSingularStringField(value: &self.vcodeType)
      case 4: try decoder.decodeSingularMessageField(value: &self.vcodeExtra)
      default: break
      }
    }
  }

  func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
    if !vcodeMd5.isEmpty { try visitor.visitSingularStringField(value: vcodeMd5, fieldNumber: 1) }
    if !vcodePicURL.isEmpty { try visitor.visitSingularStringField(value: vcodePicURL, fieldNumber: 2) }
    if !vcodeType.isEmpty { try visitor.visitSingularStringField(value: vcodeType, fieldNumber: 3) }
    if let extra = vcodeExtra { try visitor.visitSingularMessageField(value: extra, fieldNumber: 4) }
    try unknownFields.traverse(visitor: &visitor)
  }

  func isEqualTo(message: any SwiftProtobuf.Message) -> Bool {
    guard let other = message as? Self else { return false }
    return self == other
  }
}

nonisolated struct Tieba_Write_PostAntiInfo: SwiftProtobuf.Message, Sendable, Hashable {
  static let protoMessageName: String = "tieba.PostAntiInfo"

  var confilterHitwords: [String] = []
  var needVcode: String = ""
  var vcodeMd5: String = ""
  var vcodePrevType: String = ""
  var vcodeType: String = ""
  var passToken: String = ""
  var blockContent: String = ""
  var blockCancel: String = ""
  var blockConfirm: String = ""
  var vcodePicURL: String = ""
  var vcodeExtra: Tieba_Write_VcodeExtra? = nil
  var unknownFields = SwiftProtobuf.UnknownStorage()

  init() {}

  mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
    while let fieldNumber = try decoder.nextFieldNumber() {
      switch fieldNumber {
      case 2: try decoder.decodeRepeatedStringField(value: &self.confilterHitwords)
      case 3: try decoder.decodeSingularStringField(value: &self.needVcode)
      case 4: try decoder.decodeSingularStringField(value: &self.vcodeMd5)
      case 5: try decoder.decodeSingularStringField(value: &self.vcodePrevType)
      case 6: try decoder.decodeSingularStringField(value: &self.vcodeType)
      case 7: try decoder.decodeSingularStringField(value: &self.passToken)
      case 8: try decoder.decodeSingularStringField(value: &self.blockContent)
      case 9: try decoder.decodeSingularStringField(value: &self.blockCancel)
      case 10: try decoder.decodeSingularStringField(value: &self.blockConfirm)
      case 12: try decoder.decodeSingularStringField(value: &self.vcodePicURL)
      case 13: try decoder.decodeSingularMessageField(value: &self.vcodeExtra)
      default: break
      }
    }
  }

  func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
    if !confilterHitwords.isEmpty { try visitor.visitRepeatedStringField(value: confilterHitwords, fieldNumber: 2) }
    if !needVcode.isEmpty { try visitor.visitSingularStringField(value: needVcode, fieldNumber: 3) }
    if !vcodeMd5.isEmpty { try visitor.visitSingularStringField(value: vcodeMd5, fieldNumber: 4) }
    if !vcodePrevType.isEmpty { try visitor.visitSingularStringField(value: vcodePrevType, fieldNumber: 5) }
    if !vcodeType.isEmpty { try visitor.visitSingularStringField(value: vcodeType, fieldNumber: 6) }
    if !passToken.isEmpty { try visitor.visitSingularStringField(value: passToken, fieldNumber: 7) }
    if !blockContent.isEmpty { try visitor.visitSingularStringField(value: blockContent, fieldNumber: 8) }
    if !blockCancel.isEmpty { try visitor.visitSingularStringField(value: blockCancel, fieldNumber: 9) }
    if !blockConfirm.isEmpty { try visitor.visitSingularStringField(value: blockConfirm, fieldNumber: 10) }
    if !vcodePicURL.isEmpty { try visitor.visitSingularStringField(value: vcodePicURL, fieldNumber: 12) }
    if let extra = vcodeExtra { try visitor.visitSingularMessageField(value: extra, fieldNumber: 13) }
    try unknownFields.traverse(visitor: &visitor)
  }

  func isEqualTo(message: any SwiftProtobuf.Message) -> Bool {
    guard let other = message as? Self else { return false }
    return self == other
  }
}

// MARK: - AddPost (cmd=309731)

nonisolated struct Tieba_Write_AddPostRequest: SwiftProtobuf.Message, Sendable, Hashable {
  static let protoMessageName: String = "tieba.addPost.AddPostRequest"

  var data: Tieba_Write_AddPostRequestData? = nil
  var unknownFields = SwiftProtobuf.UnknownStorage()

  init() {}

  mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
    while let fieldNumber = try decoder.nextFieldNumber() {
      switch fieldNumber {
      case 1: try decoder.decodeSingularMessageField(value: &self.data)
      default: break
      }
    }
  }

  func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
    if let data { try visitor.visitSingularMessageField(value: data, fieldNumber: 1) }
    try unknownFields.traverse(visitor: &visitor)
  }

  func isEqualTo(message: any SwiftProtobuf.Message) -> Bool {
    guard let other = message as? Self else { return false }
    return self == other
  }
}

nonisolated struct Tieba_Write_AddPostRequestData: SwiftProtobuf.Message, Sendable, Hashable {
  static let protoMessageName: String = "tieba.addPost.AddPostRequestData"

  var common: Tieba_CommonRequest? = nil
  var tbs: String = ""
  var anonymous: String = ""
  var canNoForum: String = ""
  var isFeedback: String = ""
  var takephotoNum: String = ""
  var entranceType: String = ""
  var vcode: String = ""
  var vcodeMd5: String = ""
  var vcodeType: String = ""
  var vcodeTag: String = ""
  var newVcode: String = ""
  var content: String = ""
  var replyUID: String? = nil
  var fid: String = ""
  var vFid: String? = nil
  var vFname: String? = nil
  var kw: String = ""
  var isBarrage: String? = nil
  var barrageTime: String? = nil
  var tid: String = ""
  var quoteID: String? = nil
  var isTwzhiboThread: String? = nil
  var floorNum: String? = nil
  var repostid: String? = nil
  var subPostID: String? = nil
  var isAd: String = ""
  var isAddition: String? = nil
  var isGiftpost: String? = nil
  var postFrom: String? = nil
  var nameShow: String = ""
  var isPictxt: String = ""
  var showCustomFigure: Int32? = nil
  var isShowBless: Int32? = nil
  var unknownFields = SwiftProtobuf.UnknownStorage()

  init() {}

  mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
    while let fieldNumber = try decoder.nextFieldNumber() {
      switch fieldNumber {
      case 1: try decoder.decodeSingularMessageField(value: &self.common)
      case 4: try decoder.decodeSingularStringField(value: &self.tbs)
      case 6: try decoder.decodeSingularStringField(value: &self.anonymous)
      case 7: try decoder.decodeSingularStringField(value: &self.canNoForum)
      case 8: try decoder.decodeSingularStringField(value: &self.isFeedback)
      case 9: try decoder.decodeSingularStringField(value: &self.takephotoNum)
      case 10: try decoder.decodeSingularStringField(value: &self.entranceType)
      case 13: try decoder.decodeSingularStringField(value: &self.vcode)
      case 14: try decoder.decodeSingularStringField(value: &self.vcodeMd5)
      case 15: try decoder.decodeSingularStringField(value: &self.vcodeType)
      case 16: try decoder.decodeSingularStringField(value: &self.vcodeTag)
      case 18: try decoder.decodeSingularStringField(value: &self.newVcode)
      case 19: try decoder.decodeSingularStringField(value: &self.content)
      case 20: try decoder.decodeSingularStringField(value: &self.replyUID)
      case 26: try decoder.decodeSingularStringField(value: &self.fid)
      case 28: try decoder.decodeSingularStringField(value: &self.vFid)
      case 29: try decoder.decodeSingularStringField(value: &self.vFname)
      case 30: try decoder.decodeSingularStringField(value: &self.kw)
      case 31: try decoder.decodeSingularStringField(value: &self.isBarrage)
      case 32: try decoder.decodeSingularStringField(value: &self.barrageTime)
      case 45: try decoder.decodeSingularStringField(value: &self.tid)
      case 46: try decoder.decodeSingularStringField(value: &self.quoteID)
      case 47: try decoder.decodeSingularStringField(value: &self.isTwzhiboThread)
      case 48: try decoder.decodeSingularStringField(value: &self.floorNum)
      case 49: try decoder.decodeSingularStringField(value: &self.repostid)
      case 50: try decoder.decodeSingularStringField(value: &self.subPostID)
      case 51: try decoder.decodeSingularStringField(value: &self.isAd)
      case 52: try decoder.decodeSingularStringField(value: &self.isAddition)
      case 53: try decoder.decodeSingularStringField(value: &self.isGiftpost)
      case 55: try decoder.decodeSingularStringField(value: &self.postFrom)
      case 58: try decoder.decodeSingularStringField(value: &self.nameShow)
      case 60: try decoder.decodeSingularStringField(value: &self.isPictxt)
      case 64: try decoder.decodeSingularInt32Field(value: &self.showCustomFigure)
      case 67: try decoder.decodeSingularInt32Field(value: &self.isShowBless)
      default: break
      }
    }
  }

  func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
    if let common { try visitor.visitSingularMessageField(value: common, fieldNumber: 1) }
    if !tbs.isEmpty { try visitor.visitSingularStringField(value: tbs, fieldNumber: 4) }
    if !anonymous.isEmpty { try visitor.visitSingularStringField(value: anonymous, fieldNumber: 6) }
    if !canNoForum.isEmpty { try visitor.visitSingularStringField(value: canNoForum, fieldNumber: 7) }
    if !isFeedback.isEmpty { try visitor.visitSingularStringField(value: isFeedback, fieldNumber: 8) }
    if !takephotoNum.isEmpty { try visitor.visitSingularStringField(value: takephotoNum, fieldNumber: 9) }
    if !entranceType.isEmpty { try visitor.visitSingularStringField(value: entranceType, fieldNumber: 10) }
    if !vcode.isEmpty { try visitor.visitSingularStringField(value: vcode, fieldNumber: 13) }
    if !vcodeMd5.isEmpty { try visitor.visitSingularStringField(value: vcodeMd5, fieldNumber: 14) }
    if !vcodeType.isEmpty { try visitor.visitSingularStringField(value: vcodeType, fieldNumber: 15) }
    if !vcodeTag.isEmpty { try visitor.visitSingularStringField(value: vcodeTag, fieldNumber: 16) }
    if !newVcode.isEmpty { try visitor.visitSingularStringField(value: newVcode, fieldNumber: 18) }
    if !content.isEmpty { try visitor.visitSingularStringField(value: content, fieldNumber: 19) }
    if let v = replyUID { try visitor.visitSingularStringField(value: v, fieldNumber: 20) }
    if !fid.isEmpty { try visitor.visitSingularStringField(value: fid, fieldNumber: 26) }
    if let v = vFid { try visitor.visitSingularStringField(value: v, fieldNumber: 28) }
    if let v = vFname { try visitor.visitSingularStringField(value: v, fieldNumber: 29) }
    if !kw.isEmpty { try visitor.visitSingularStringField(value: kw, fieldNumber: 30) }
    if let v = isBarrage { try visitor.visitSingularStringField(value: v, fieldNumber: 31) }
    if let v = barrageTime { try visitor.visitSingularStringField(value: v, fieldNumber: 32) }
    if !tid.isEmpty { try visitor.visitSingularStringField(value: tid, fieldNumber: 45) }
    if let v = quoteID { try visitor.visitSingularStringField(value: v, fieldNumber: 46) }
    if let v = isTwzhiboThread { try visitor.visitSingularStringField(value: v, fieldNumber: 47) }
    if let v = floorNum { try visitor.visitSingularStringField(value: v, fieldNumber: 48) }
    if let v = repostid { try visitor.visitSingularStringField(value: v, fieldNumber: 49) }
    if let v = subPostID { try visitor.visitSingularStringField(value: v, fieldNumber: 50) }
    if !isAd.isEmpty { try visitor.visitSingularStringField(value: isAd, fieldNumber: 51) }
    if let v = isAddition { try visitor.visitSingularStringField(value: v, fieldNumber: 52) }
    if let v = isGiftpost { try visitor.visitSingularStringField(value: v, fieldNumber: 53) }
    if let v = postFrom { try visitor.visitSingularStringField(value: v, fieldNumber: 55) }
    if !nameShow.isEmpty { try visitor.visitSingularStringField(value: nameShow, fieldNumber: 58) }
    if !isPictxt.isEmpty { try visitor.visitSingularStringField(value: isPictxt, fieldNumber: 60) }
    if let v = showCustomFigure { try visitor.visitSingularInt32Field(value: v, fieldNumber: 64) }
    if let v = isShowBless { try visitor.visitSingularInt32Field(value: v, fieldNumber: 67) }
    try unknownFields.traverse(visitor: &visitor)
  }

  func isEqualTo(message: any SwiftProtobuf.Message) -> Bool {
    guard let other = message as? Self else { return false }
    return self == other
  }
}

nonisolated struct Tieba_Write_AddPostResponseData: SwiftProtobuf.Message, Sendable, Hashable {
  static let protoMessageName: String = "tieba.addPost.AddPostResponseData"

  var opgroup: String = ""
  var tid: String = ""
  var pid: String = ""
  var msg: String = ""
  var preMsg: String = ""
  var info: Tieba_Write_PostAntiInfo? = nil
  var anti: Tieba_Write_VcodeInfo? = nil
  var extMsg: String = ""
  var unknownFields = SwiftProtobuf.UnknownStorage()

  init() {}

  mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
    while let fieldNumber = try decoder.nextFieldNumber() {
      switch fieldNumber {
      case 1: try decoder.decodeSingularStringField(value: &self.opgroup)
      case 2: try decoder.decodeSingularStringField(value: &self.tid)
      case 3: try decoder.decodeSingularStringField(value: &self.pid)
      case 5: try decoder.decodeSingularStringField(value: &self.msg)
      case 6: try decoder.decodeSingularStringField(value: &self.preMsg)
      case 14: try decoder.decodeSingularMessageField(value: &self.info)
      case 17: try decoder.decodeSingularMessageField(value: &self.anti)
      case 18: try decoder.decodeSingularStringField(value: &self.extMsg)
      default: break
      }
    }
  }

  func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
    if !opgroup.isEmpty { try visitor.visitSingularStringField(value: opgroup, fieldNumber: 1) }
    if !tid.isEmpty { try visitor.visitSingularStringField(value: tid, fieldNumber: 2) }
    if !pid.isEmpty { try visitor.visitSingularStringField(value: pid, fieldNumber: 3) }
    if !msg.isEmpty { try visitor.visitSingularStringField(value: msg, fieldNumber: 5) }
    if !preMsg.isEmpty { try visitor.visitSingularStringField(value: preMsg, fieldNumber: 6) }
    if let info { try visitor.visitSingularMessageField(value: info, fieldNumber: 14) }
    if let anti { try visitor.visitSingularMessageField(value: anti, fieldNumber: 17) }
    if !extMsg.isEmpty { try visitor.visitSingularStringField(value: extMsg, fieldNumber: 18) }
    try unknownFields.traverse(visitor: &visitor)
  }

  func isEqualTo(message: any SwiftProtobuf.Message) -> Bool {
    guard let other = message as? Self else { return false }
    return self == other
  }
}

nonisolated struct Tieba_Write_AddPostResponse: SwiftProtobuf.Message, Sendable, Hashable {
  static let protoMessageName: String = "tieba.addPost.AddPostResponse"

  var error: Tieba_Error? = nil
  var data: Tieba_Write_AddPostResponseData? = nil
  var unknownFields = SwiftProtobuf.UnknownStorage()

  init() {}

  mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
    while let fieldNumber = try decoder.nextFieldNumber() {
      switch fieldNumber {
      case 1: try decoder.decodeSingularMessageField(value: &self.error)
      case 2: try decoder.decodeSingularMessageField(value: &self.data)
      default: break
      }
    }
  }

  func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
    if let error { try visitor.visitSingularMessageField(value: error, fieldNumber: 1) }
    if let data { try visitor.visitSingularMessageField(value: data, fieldNumber: 2) }
    try unknownFields.traverse(visitor: &visitor)
  }

  func isEqualTo(message: any SwiftProtobuf.Message) -> Bool {
    guard let other = message as? Self else { return false }
    return self == other
  }
}

// MARK: - AddThread (cmd=309730)

nonisolated struct Tieba_Write_AddThreadRequest: SwiftProtobuf.Message, Sendable, Hashable {
  static let protoMessageName: String = "tieba.addThread.AddThreadRequest"

  var data: Tieba_Write_AddThreadRequestData? = nil
  var unknownFields = SwiftProtobuf.UnknownStorage()

  init() {}

  mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
    while let fieldNumber = try decoder.nextFieldNumber() {
      switch fieldNumber {
      case 1: try decoder.decodeSingularMessageField(value: &self.data)
      default: break
      }
    }
  }

  func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
    if let data { try visitor.visitSingularMessageField(value: data, fieldNumber: 1) }
    try unknownFields.traverse(visitor: &visitor)
  }

  func isEqualTo(message: any SwiftProtobuf.Message) -> Bool {
    guard let other = message as? Self else { return false }
    return self == other
  }
}

nonisolated struct Tieba_Write_AddThreadRequestData: SwiftProtobuf.Message, Sendable, Hashable {
  static let protoMessageName: String = "tieba.addThread.AddThreadRequestData"

  var common: Tieba_CommonRequest? = nil
  var tbs: String = ""
  var anonymous: String = ""
  var canNoForum: String = ""
  var isFeedback: String = ""
  var takephotoNum: String = ""
  var entranceType: String = ""
  var vcode: String = ""
  var vcodeMd5: String = ""
  var vcodeType: String = ""
  var vcodeTag: String = ""
  var newVcode: String = ""
  var content: String = ""
  var fid: String = ""
  var kw: String = ""
  var isHide: String = ""
  var callFrom: String = ""
  var title: String = ""
  var isNtitle: String = ""
  var isLocation: String = ""
  var nameShow: String = ""
  var isPictxt: String = ""
  var showCustomFigure: Int32 = 0
  var isShowBless: Int32 = 0
  var unknownFields = SwiftProtobuf.UnknownStorage()

  init() {}

  mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
    while let fieldNumber = try decoder.nextFieldNumber() {
      switch fieldNumber {
      case 1: try decoder.decodeSingularMessageField(value: &self.common)
      case 4: try decoder.decodeSingularStringField(value: &self.tbs)
      case 6: try decoder.decodeSingularStringField(value: &self.anonymous)
      case 7: try decoder.decodeSingularStringField(value: &self.canNoForum)
      case 8: try decoder.decodeSingularStringField(value: &self.isFeedback)
      case 9: try decoder.decodeSingularStringField(value: &self.takephotoNum)
      case 10: try decoder.decodeSingularStringField(value: &self.entranceType)
      case 13: try decoder.decodeSingularStringField(value: &self.vcode)
      case 14: try decoder.decodeSingularStringField(value: &self.vcodeMd5)
      case 15: try decoder.decodeSingularStringField(value: &self.vcodeType)
      case 16: try decoder.decodeSingularStringField(value: &self.vcodeTag)
      case 18: try decoder.decodeSingularStringField(value: &self.newVcode)
      case 19: try decoder.decodeSingularStringField(value: &self.content)
      case 26: try decoder.decodeSingularStringField(value: &self.fid)
      case 27: try decoder.decodeSingularStringField(value: &self.kw)
      case 29: try decoder.decodeSingularStringField(value: &self.isHide)
      case 37: try decoder.decodeSingularStringField(value: &self.callFrom)
      case 38: try decoder.decodeSingularStringField(value: &self.title)
      case 41: try decoder.decodeSingularStringField(value: &self.isNtitle)
      case 44: try decoder.decodeSingularStringField(value: &self.isLocation)
      case 75: try decoder.decodeSingularStringField(value: &self.nameShow)
      case 77: try decoder.decodeSingularStringField(value: &self.isPictxt)
      case 80: try decoder.decodeSingularInt32Field(value: &self.showCustomFigure)
      case 87: try decoder.decodeSingularInt32Field(value: &self.isShowBless)
      default: break
      }
    }
  }

  func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
    if let common { try visitor.visitSingularMessageField(value: common, fieldNumber: 1) }
    if !tbs.isEmpty { try visitor.visitSingularStringField(value: tbs, fieldNumber: 4) }
    if !anonymous.isEmpty { try visitor.visitSingularStringField(value: anonymous, fieldNumber: 6) }
    if !canNoForum.isEmpty { try visitor.visitSingularStringField(value: canNoForum, fieldNumber: 7) }
    if !isFeedback.isEmpty { try visitor.visitSingularStringField(value: isFeedback, fieldNumber: 8) }
    if !takephotoNum.isEmpty { try visitor.visitSingularStringField(value: takephotoNum, fieldNumber: 9) }
    if !entranceType.isEmpty { try visitor.visitSingularStringField(value: entranceType, fieldNumber: 10) }
    if !vcode.isEmpty { try visitor.visitSingularStringField(value: vcode, fieldNumber: 13) }
    if !vcodeMd5.isEmpty { try visitor.visitSingularStringField(value: vcodeMd5, fieldNumber: 14) }
    if !vcodeType.isEmpty { try visitor.visitSingularStringField(value: vcodeType, fieldNumber: 15) }
    if !vcodeTag.isEmpty { try visitor.visitSingularStringField(value: vcodeTag, fieldNumber: 16) }
    if !newVcode.isEmpty { try visitor.visitSingularStringField(value: newVcode, fieldNumber: 18) }
    if !content.isEmpty { try visitor.visitSingularStringField(value: content, fieldNumber: 19) }
    if !fid.isEmpty { try visitor.visitSingularStringField(value: fid, fieldNumber: 26) }
    if !kw.isEmpty { try visitor.visitSingularStringField(value: kw, fieldNumber: 27) }
    if !isHide.isEmpty { try visitor.visitSingularStringField(value: isHide, fieldNumber: 29) }
    if !callFrom.isEmpty { try visitor.visitSingularStringField(value: callFrom, fieldNumber: 37) }
    if !title.isEmpty { try visitor.visitSingularStringField(value: title, fieldNumber: 38) }
    if !isNtitle.isEmpty { try visitor.visitSingularStringField(value: isNtitle, fieldNumber: 41) }
    if !isLocation.isEmpty { try visitor.visitSingularStringField(value: isLocation, fieldNumber: 44) }
    if !nameShow.isEmpty { try visitor.visitSingularStringField(value: nameShow, fieldNumber: 75) }
    if !isPictxt.isEmpty { try visitor.visitSingularStringField(value: isPictxt, fieldNumber: 77) }
    if showCustomFigure != 0 { try visitor.visitSingularInt32Field(value: showCustomFigure, fieldNumber: 80) }
    if isShowBless != 0 { try visitor.visitSingularInt32Field(value: isShowBless, fieldNumber: 87) }
    try unknownFields.traverse(visitor: &visitor)
  }

  func isEqualTo(message: any SwiftProtobuf.Message) -> Bool {
    guard let other = message as? Self else { return false }
    return self == other
  }
}

nonisolated struct Tieba_Write_AddThreadResponseData: SwiftProtobuf.Message, Sendable, Hashable {
  static let protoMessageName: String = "tieba.addThread.AddThreadResponseData"

  var opgroup: String = ""
  var tid: String = ""
  var pid: String = ""
  var msg: String = ""
  var preMsg: String = ""
  var info: Tieba_Write_PostAntiInfo? = nil
  var extMsg: String = ""
  var unknownFields = SwiftProtobuf.UnknownStorage()

  init() {}

  mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
    while let fieldNumber = try decoder.nextFieldNumber() {
      switch fieldNumber {
      case 1: try decoder.decodeSingularStringField(value: &self.opgroup)
      case 2: try decoder.decodeSingularStringField(value: &self.tid)
      case 3: try decoder.decodeSingularStringField(value: &self.pid)
      case 5: try decoder.decodeSingularStringField(value: &self.msg)
      case 6: try decoder.decodeSingularStringField(value: &self.preMsg)
      case 14: try decoder.decodeSingularMessageField(value: &self.info)
      case 18: try decoder.decodeSingularStringField(value: &self.extMsg)
      default: break
      }
    }
  }

  func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
    if !opgroup.isEmpty { try visitor.visitSingularStringField(value: opgroup, fieldNumber: 1) }
    if !tid.isEmpty { try visitor.visitSingularStringField(value: tid, fieldNumber: 2) }
    if !pid.isEmpty { try visitor.visitSingularStringField(value: pid, fieldNumber: 3) }
    if !msg.isEmpty { try visitor.visitSingularStringField(value: msg, fieldNumber: 5) }
    if !preMsg.isEmpty { try visitor.visitSingularStringField(value: preMsg, fieldNumber: 6) }
    if let info { try visitor.visitSingularMessageField(value: info, fieldNumber: 14) }
    if !extMsg.isEmpty { try visitor.visitSingularStringField(value: extMsg, fieldNumber: 18) }
    try unknownFields.traverse(visitor: &visitor)
  }

  func isEqualTo(message: any SwiftProtobuf.Message) -> Bool {
    guard let other = message as? Self else { return false }
    return self == other
  }
}

nonisolated struct Tieba_Write_AddThreadResponse: SwiftProtobuf.Message, Sendable, Hashable {
  static let protoMessageName: String = "tieba.addThread.AddThreadResponse"

  var error: Tieba_Error? = nil
  var data: Tieba_Write_AddThreadResponseData? = nil
  var unknownFields = SwiftProtobuf.UnknownStorage()

  init() {}

  mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
    while let fieldNumber = try decoder.nextFieldNumber() {
      switch fieldNumber {
      case 1: try decoder.decodeSingularMessageField(value: &self.error)
      case 2: try decoder.decodeSingularMessageField(value: &self.data)
      default: break
      }
    }
  }

  func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
    if let error { try visitor.visitSingularMessageField(value: error, fieldNumber: 1) }
    if let data { try visitor.visitSingularMessageField(value: data, fieldNumber: 2) }
    try unknownFields.traverse(visitor: &visitor)
  }

  func isEqualTo(message: any SwiftProtobuf.Message) -> Bool {
    guard let other = message as? Self else { return false }
    return self == other
  }
}


// MARK: - SetUserBlack (cmd=309697)

nonisolated struct Tieba_Write_PermissionList: SwiftProtobuf.Message, Sendable, Hashable {
  static let protoMessageName: String = "tieba.setUserBlack.PermissionList"

  /// 1 = 拉黑限制，2 = 解除限制
  var follow: Int32 = 0
  var interact: Int32 = 0
  var chat: Int32 = 0
  var unknownFields = SwiftProtobuf.UnknownStorage()

  init() {}

  mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
    while let fieldNumber = try decoder.nextFieldNumber() {
      switch fieldNumber {
      case 1: try decoder.decodeSingularInt32Field(value: &self.follow)
      case 2: try decoder.decodeSingularInt32Field(value: &self.interact)
      case 3: try decoder.decodeSingularInt32Field(value: &self.chat)
      default: break
      }
    }
  }

  func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
    if follow != 0 { try visitor.visitSingularInt32Field(value: follow, fieldNumber: 1) }
    if interact != 0 { try visitor.visitSingularInt32Field(value: interact, fieldNumber: 2) }
    if chat != 0 { try visitor.visitSingularInt32Field(value: chat, fieldNumber: 3) }
    try unknownFields.traverse(visitor: &visitor)
  }

  func isEqualTo(message: any SwiftProtobuf.Message) -> Bool {
    guard let other = message as? Self else { return false }
    return self == other
  }
}

nonisolated struct Tieba_Write_SetUserBlackRequestData: SwiftProtobuf.Message, Sendable, Hashable {
  static let protoMessageName: String = "tieba.setUserBlack.DataReq"

  var common: Tieba_CommonRequest? = nil
  var blackUID: Int64 = 0
  var permList: Tieba_Write_PermissionList? = nil
  var unknownFields = SwiftProtobuf.UnknownStorage()

  init() {}

  mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
    while let fieldNumber = try decoder.nextFieldNumber() {
      switch fieldNumber {
      case 1: try decoder.decodeSingularMessageField(value: &self.common)
      case 2: try decoder.decodeSingularInt64Field(value: &self.blackUID)
      case 3: try decoder.decodeSingularMessageField(value: &self.permList)
      default: break
      }
    }
  }

  func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
    if let common { try visitor.visitSingularMessageField(value: common, fieldNumber: 1) }
    if blackUID != 0 { try visitor.visitSingularInt64Field(value: blackUID, fieldNumber: 2) }
    if let permList { try visitor.visitSingularMessageField(value: permList, fieldNumber: 3) }
    try unknownFields.traverse(visitor: &visitor)
  }

  func isEqualTo(message: any SwiftProtobuf.Message) -> Bool {
    guard let other = message as? Self else { return false }
    return self == other
  }
}

nonisolated struct Tieba_Write_SetUserBlackRequest: SwiftProtobuf.Message, Sendable, Hashable {
  static let protoMessageName: String = "tieba.setUserBlack.SetUserBlackReqIdl"

  var data: Tieba_Write_SetUserBlackRequestData? = nil
  var unknownFields = SwiftProtobuf.UnknownStorage()

  init() {}

  mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
    while let fieldNumber = try decoder.nextFieldNumber() {
      switch fieldNumber {
      case 1: try decoder.decodeSingularMessageField(value: &self.data)
      default: break
      }
    }
  }

  func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
    if let data { try visitor.visitSingularMessageField(value: data, fieldNumber: 1) }
    try unknownFields.traverse(visitor: &visitor)
  }

  func isEqualTo(message: any SwiftProtobuf.Message) -> Bool {
    guard let other = message as? Self else { return false }
    return self == other
  }
}

nonisolated struct Tieba_Write_SetUserBlackResponse: SwiftProtobuf.Message, Sendable, Hashable {
  static let protoMessageName: String = "tieba.setUserBlack.SetUserBlackResIdl"

  var error: Tieba_Error? = nil
  var unknownFields = SwiftProtobuf.UnknownStorage()

  init() {}

  mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
    while let fieldNumber = try decoder.nextFieldNumber() {
      switch fieldNumber {
      case 1: try decoder.decodeSingularMessageField(value: &self.error)
      default: break
      }
    }
  }

  func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
    if let error { try visitor.visitSingularMessageField(value: error, fieldNumber: 1) }
    try unknownFields.traverse(visitor: &visitor)
  }

  func isEqualTo(message: any SwiftProtobuf.Message) -> Bool {
    guard let other = message as? Self else { return false }
    return self == other
  }
}
