// 贴吧私信 WebSocket IM Protobuf 协议定义（字段编号逐条核对自官方 TBClient 22.15.1
// 内嵌 FileDescriptorProto：`im.proto` / `updateClientInfo` / `getGroupMsg` /
// `commitPersonalMsg` / `commitReceivedPmsg` / `pushNotify`）。
import Foundation
import SwiftProtobuf

// MARK: - 通用子消息

nonisolated struct TiebaIM_Error: SwiftProtobuf.Message, Sendable, Hashable {
  static let protoMessageName: String = "protobuf.Error"

  var errorno: Int32 = 0
  var usermsg: String = ""
  var unknownFields = SwiftProtobuf.UnknownStorage()

  init() {}

  mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
    while let fieldNumber = try decoder.nextFieldNumber() {
      switch fieldNumber {
      case 1: try decoder.decodeSingularInt32Field(value: &self.errorno)
      case 2: try decoder.decodeSingularStringField(value: &self.usermsg)
      default: break
      }
    }
  }

  func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
    if errorno != 0 { try visitor.visitSingularInt32Field(value: errorno, fieldNumber: 1) }
    if !usermsg.isEmpty { try visitor.visitSingularStringField(value: usermsg, fieldNumber: 2) }
    try unknownFields.traverse(visitor: &visitor)
  }

  func isEqualTo(message: any SwiftProtobuf.Message) -> Bool {
    guard let other = message as? Self else { return false }
    return self == other
  }
}

nonisolated struct TiebaIM_BlockInfo: SwiftProtobuf.Message, Sendable, Hashable {
  static let protoMessageName: String = "protobuf.BlockInfo"

  var blockErrno: Int32 = 0
  var blockErrmsg: String = ""
  var blockDealurl: String = ""
  var blockConfirm: String = ""
  var blockCancel: String = ""
  var unknownFields = SwiftProtobuf.UnknownStorage()

  init() {}

  mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
    while let fieldNumber = try decoder.nextFieldNumber() {
      switch fieldNumber {
      case 1: try decoder.decodeSingularInt32Field(value: &self.blockErrno)
      case 2: try decoder.decodeSingularStringField(value: &self.blockErrmsg)
      case 3: try decoder.decodeSingularStringField(value: &self.blockDealurl)
      case 4: try decoder.decodeSingularStringField(value: &self.blockConfirm)
      case 5: try decoder.decodeSingularStringField(value: &self.blockCancel)
      default: break
      }
    }
  }

  func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
    if blockErrno != 0 { try visitor.visitSingularInt32Field(value: blockErrno, fieldNumber: 1) }
    if !blockErrmsg.isEmpty { try visitor.visitSingularStringField(value: blockErrmsg, fieldNumber: 2) }
    if !blockDealurl.isEmpty { try visitor.visitSingularStringField(value: blockDealurl, fieldNumber: 3) }
    if !blockConfirm.isEmpty { try visitor.visitSingularStringField(value: blockConfirm, fieldNumber: 4) }
    if !blockCancel.isEmpty { try visitor.visitSingularStringField(value: blockCancel, fieldNumber: 5) }
    try unknownFields.traverse(visitor: &visitor)
  }

  func isEqualTo(message: any SwiftProtobuf.Message) -> Bool {
    guard let other = message as? Self else { return false }
    return self == other
  }
}

nonisolated struct TiebaIM_UserInfo: SwiftProtobuf.Message, Sendable, Hashable {
  static let protoMessageName: String = "protobuf.UserInfo"

  var userId: Int64 = 0
  var userName: String = ""
  var nickName: String = ""
  var portrait: String = ""
  var userType: Int32 = 0
  var userNameShow: String = ""
  var bjhAvatar: String = ""
  var unknownFields = SwiftProtobuf.UnknownStorage()

  init() {}

  var displayName: String {
    if !userNameShow.isEmpty { return userNameShow }
    if !nickName.isEmpty { return nickName }
    if !userName.isEmpty { return userName }
    return userId > 0 ? "用户 \(userId)" : "贴吧用户"
  }

  mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
    while let fieldNumber = try decoder.nextFieldNumber() {
      switch fieldNumber {
      case 1: try decoder.decodeSingularInt64Field(value: &self.userId)
      case 2: try decoder.decodeSingularStringField(value: &self.userName)
      case 3: try decoder.decodeSingularStringField(value: &self.nickName)
      case 4: try decoder.decodeSingularStringField(value: &self.portrait)
      case 15: try decoder.decodeSingularInt32Field(value: &self.userType)
      case 18: try decoder.decodeSingularStringField(value: &self.userNameShow)
      case 19: try decoder.decodeSingularStringField(value: &self.bjhAvatar)
      default: break
      }
    }
  }

  func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
    if userId != 0 { try visitor.visitSingularInt64Field(value: userId, fieldNumber: 1) }
    if !userName.isEmpty { try visitor.visitSingularStringField(value: userName, fieldNumber: 2) }
    if !nickName.isEmpty { try visitor.visitSingularStringField(value: nickName, fieldNumber: 3) }
    if !portrait.isEmpty { try visitor.visitSingularStringField(value: portrait, fieldNumber: 4) }
    if userType != 0 { try visitor.visitSingularInt32Field(value: userType, fieldNumber: 15) }
    if !userNameShow.isEmpty { try visitor.visitSingularStringField(value: userNameShow, fieldNumber: 18) }
    if !bjhAvatar.isEmpty { try visitor.visitSingularStringField(value: bjhAvatar, fieldNumber: 19) }
    try unknownFields.traverse(visitor: &visitor)
  }

  func isEqualTo(message: any SwiftProtobuf.Message) -> Bool {
    guard let other = message as? Self else { return false }
    return self == other
  }
}

nonisolated struct TiebaIM_GroupInfo: SwiftProtobuf.Message, Sendable, Hashable {
  static let protoMessageName: String = "protobuf.GroupInfo"

  var groupId: Int64 = 0
  var name: String = ""
  var portrait: String = ""
  var groupType: Int32 = 0
  var lastMsgId: Int64 = 0
  var lastMsgTime: Int32 = 0
  var unknownFields = SwiftProtobuf.UnknownStorage()

  init() {}

  mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
    while let fieldNumber = try decoder.nextFieldNumber() {
      switch fieldNumber {
      case 1: try decoder.decodeSingularInt64Field(value: &self.groupId)
      case 3: try decoder.decodeSingularStringField(value: &self.name)
      case 5: try decoder.decodeSingularStringField(value: &self.portrait)
      case 20: try decoder.decodeSingularInt32Field(value: &self.groupType)
      case 21: try decoder.decodeSingularInt64Field(value: &self.lastMsgId)
      case 30: try decoder.decodeSingularInt32Field(value: &self.lastMsgTime)
      default: break
      }
    }
  }

  func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
    if groupId != 0 { try visitor.visitSingularInt64Field(value: groupId, fieldNumber: 1) }
    if !name.isEmpty { try visitor.visitSingularStringField(value: name, fieldNumber: 3) }
    if !portrait.isEmpty { try visitor.visitSingularStringField(value: portrait, fieldNumber: 5) }
    if groupType != 0 { try visitor.visitSingularInt32Field(value: groupType, fieldNumber: 20) }
    if lastMsgId != 0 { try visitor.visitSingularInt64Field(value: lastMsgId, fieldNumber: 21) }
    if lastMsgTime != 0 { try visitor.visitSingularInt32Field(value: lastMsgTime, fieldNumber: 30) }
    try unknownFields.traverse(visitor: &visitor)
  }

  func isEqualTo(message: any SwiftProtobuf.Message) -> Bool {
    guard let other = message as? Self else { return false }
    return self == other
  }
}

nonisolated struct TiebaIM_GroupLastId: SwiftProtobuf.Message, Sendable, Hashable {
  static let protoMessageName: String = "protobuf.GroupLastId"

  var groupId: Int64 = 0
  var lastMsgId: Int64 = 0
  var excludeMid: [Int64] = []
  var unknownFields = SwiftProtobuf.UnknownStorage()

  init() {}

  mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
    while let fieldNumber = try decoder.nextFieldNumber() {
      switch fieldNumber {
      case 1: try decoder.decodeSingularInt64Field(value: &self.groupId)
      case 2: try decoder.decodeSingularInt64Field(value: &self.lastMsgId)
      case 3: try decoder.decodeRepeatedInt64Field(value: &self.excludeMid)
      default: break
      }
    }
  }

  func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
    if groupId != 0 { try visitor.visitSingularInt64Field(value: groupId, fieldNumber: 1) }
    if lastMsgId != 0 { try visitor.visitSingularInt64Field(value: lastMsgId, fieldNumber: 2) }
    if !excludeMid.isEmpty { try visitor.visitPackedInt64Field(value: excludeMid, fieldNumber: 3) }
    try unknownFields.traverse(visitor: &visitor)
  }

  func isEqualTo(message: any SwiftProtobuf.Message) -> Bool {
    guard let other = message as? Self else { return false }
    return self == other
  }
}

nonisolated struct TiebaIM_MsgInfo: SwiftProtobuf.Message, Sendable, Hashable {
  static let protoMessageName: String = "protobuf.MsgInfo"

  var msgId: Int64 = 0
  var groupId: Int64 = 0
  var msgType: Int32 = 0
  var userId: Int64 = 0
  var content: String = ""
  var status: Int32 = 0
  var duration: Int32 = 0
  var createTime: Int32 = 0
  var recordId: Int64 = 0
  var userInfo: TiebaIM_UserInfo? = nil
  var toUid: Int64 = 0
  var toUserInfo: TiebaIM_UserInfo? = nil
  var link: String = ""
  var unknownFields = SwiftProtobuf.UnknownStorage()

  init() {}

  mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
    while let fieldNumber = try decoder.nextFieldNumber() {
      switch fieldNumber {
      case 1: try decoder.decodeSingularInt64Field(value: &self.msgId)
      case 2: try decoder.decodeSingularInt64Field(value: &self.groupId)
      case 3: try decoder.decodeSingularInt32Field(value: &self.msgType)
      case 4: try decoder.decodeSingularInt64Field(value: &self.userId)
      case 5: try decoder.decodeSingularStringField(value: &self.content)
      case 6: try decoder.decodeSingularInt32Field(value: &self.status)
      case 7: try decoder.decodeSingularInt32Field(value: &self.duration)
      case 8: try decoder.decodeSingularInt32Field(value: &self.createTime)
      case 9: try decoder.decodeSingularInt64Field(value: &self.recordId)
      case 10: try decoder.decodeSingularMessageField(value: &self.userInfo)
      case 11: try decoder.decodeSingularInt64Field(value: &self.toUid)
      case 12: try decoder.decodeSingularMessageField(value: &self.toUserInfo)
      case 13: try decoder.decodeSingularStringField(value: &self.link)
      default: break
      }
    }
  }

  func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
    if msgId != 0 { try visitor.visitSingularInt64Field(value: msgId, fieldNumber: 1) }
    if groupId != 0 { try visitor.visitSingularInt64Field(value: groupId, fieldNumber: 2) }
    if msgType != 0 { try visitor.visitSingularInt32Field(value: msgType, fieldNumber: 3) }
    if userId != 0 { try visitor.visitSingularInt64Field(value: userId, fieldNumber: 4) }
    if !content.isEmpty { try visitor.visitSingularStringField(value: content, fieldNumber: 5) }
    if status != 0 { try visitor.visitSingularInt32Field(value: status, fieldNumber: 6) }
    if duration != 0 { try visitor.visitSingularInt32Field(value: duration, fieldNumber: 7) }
    if createTime != 0 { try visitor.visitSingularInt32Field(value: createTime, fieldNumber: 8) }
    if recordId != 0 { try visitor.visitSingularInt64Field(value: recordId, fieldNumber: 9) }
    if let userInfo { try visitor.visitSingularMessageField(value: userInfo, fieldNumber: 10) }
    if toUid != 0 { try visitor.visitSingularInt64Field(value: toUid, fieldNumber: 11) }
    if let toUserInfo { try visitor.visitSingularMessageField(value: toUserInfo, fieldNumber: 12) }
    if !link.isEmpty { try visitor.visitSingularStringField(value: link, fieldNumber: 13) }
    try unknownFields.traverse(visitor: &visitor)
  }

  func isEqualTo(message: any SwiftProtobuf.Message) -> Bool {
    guard let other = message as? Self else { return false }
    return self == other
  }
}

nonisolated struct TiebaIM_PusherMsgInfo: SwiftProtobuf.Message, Sendable, Hashable {
  static let protoMessageName: String = "protobuf.PusherMsgInfo"

  var groupId: Int64 = 0
  var msgId: Int64 = 0
  var pushTime: Int64 = 0
  var type: Int32 = 0
  var content: String = ""
  var et: String = ""
  var groupType: Int32 = 0
  var unknownFields = SwiftProtobuf.UnknownStorage()

  init() {}

  mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
    while let fieldNumber = try decoder.nextFieldNumber() {
      switch fieldNumber {
      case 1: try decoder.decodeSingularInt64Field(value: &self.groupId)
      case 2: try decoder.decodeSingularInt64Field(value: &self.msgId)
      case 3: try decoder.decodeSingularInt64Field(value: &self.pushTime)
      case 4: try decoder.decodeSingularInt32Field(value: &self.type)
      case 5: try decoder.decodeSingularStringField(value: &self.content)
      case 6: try decoder.decodeSingularStringField(value: &self.et)
      case 7: try decoder.decodeSingularInt32Field(value: &self.groupType)
      default: break
      }
    }
  }

  func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
    if groupId != 0 { try visitor.visitSingularInt64Field(value: groupId, fieldNumber: 1) }
    if msgId != 0 { try visitor.visitSingularInt64Field(value: msgId, fieldNumber: 2) }
    if pushTime != 0 { try visitor.visitSingularInt64Field(value: pushTime, fieldNumber: 3) }
    if type != 0 { try visitor.visitSingularInt32Field(value: type, fieldNumber: 4) }
    if !content.isEmpty { try visitor.visitSingularStringField(value: content, fieldNumber: 5) }
    if !et.isEmpty { try visitor.visitSingularStringField(value: et, fieldNumber: 6) }
    if groupType != 0 { try visitor.visitSingularInt32Field(value: groupType, fieldNumber: 7) }
    try unknownFields.traverse(visitor: &visitor)
  }

  func isEqualTo(message: any SwiftProtobuf.Message) -> Bool {
    guard let other = message as? Self else { return false }
    return self == other
  }
}

// MARK: - CMD 1001: UpdateClientInfo（握手鉴权与会话密钥交换）

nonisolated struct TiebaIM_UpdateClientInfoReqIdl: SwiftProtobuf.Message, Sendable, Hashable {
  static let protoMessageName: String = "protobuf.UpdateClientInfo.UpdateClientInfoReqIdl"

  nonisolated struct DataReq: SwiftProtobuf.Message, Sendable, Hashable {
    static let protoMessageName: String = "protobuf.UpdateClientInfo.DataReq"

    var bduss: String = ""
    var device: String = ""
    var secretKey: Data = Data()
    var stoken: String = ""
    var unknownFields = SwiftProtobuf.UnknownStorage()

    init() {}

    mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
      while let fieldNumber = try decoder.nextFieldNumber() {
        switch fieldNumber {
        case 1: try decoder.decodeSingularStringField(value: &self.bduss)
        case 2: try decoder.decodeSingularStringField(value: &self.device)
        case 3: try decoder.decodeSingularBytesField(value: &self.secretKey)
        case 12: try decoder.decodeSingularStringField(value: &self.stoken)
        default: break
        }
      }
    }

    func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
      if !bduss.isEmpty { try visitor.visitSingularStringField(value: bduss, fieldNumber: 1) }
      if !device.isEmpty { try visitor.visitSingularStringField(value: device, fieldNumber: 2) }
      if !secretKey.isEmpty { try visitor.visitSingularBytesField(value: secretKey, fieldNumber: 3) }
      if !stoken.isEmpty { try visitor.visitSingularStringField(value: stoken, fieldNumber: 12) }
      try unknownFields.traverse(visitor: &visitor)
    }

    func isEqualTo(message: any SwiftProtobuf.Message) -> Bool {
      guard let other = message as? Self else { return false }
      return self == other
    }
  }

  var cuid: String = ""
  var data: DataReq? = nil
  var unknownFields = SwiftProtobuf.UnknownStorage()

  init() {}

  mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
    while let fieldNumber = try decoder.nextFieldNumber() {
      switch fieldNumber {
      case 1: try decoder.decodeSingularStringField(value: &self.cuid)
      case 2: try decoder.decodeSingularMessageField(value: &self.data)
      default: break
      }
    }
  }

  func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
    if !cuid.isEmpty { try visitor.visitSingularStringField(value: cuid, fieldNumber: 1) }
    if let data { try visitor.visitSingularMessageField(value: data, fieldNumber: 2) }
    try unknownFields.traverse(visitor: &visitor)
  }

  func isEqualTo(message: any SwiftProtobuf.Message) -> Bool {
    guard let other = message as? Self else { return false }
    return self == other
  }
}

nonisolated struct TiebaIM_UpdateClientInfoResIdl: SwiftProtobuf.Message, Sendable, Hashable {
  static let protoMessageName: String = "protobuf.UpdateClientInfo.UpdateClientInfoResIdl"

  nonisolated struct DataRes: SwiftProtobuf.Message, Sendable, Hashable {
    static let protoMessageName: String = "protobuf.UpdateClientInfo.DataRes"

    var groupInfo: [TiebaIM_GroupInfo] = []
    var userInfo: TiebaIM_UserInfo? = nil
    var heartbeatInterval: [Int32] = []
    var isUserAvailable: Int64 = 0
    var unknownFields = SwiftProtobuf.UnknownStorage()

    init() {}

    mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
      while let fieldNumber = try decoder.nextFieldNumber() {
        switch fieldNumber {
        case 1: try decoder.decodeRepeatedMessageField(value: &self.groupInfo)
        case 2: try decoder.decodeSingularMessageField(value: &self.userInfo)
        case 4: try decoder.decodeRepeatedInt32Field(value: &self.heartbeatInterval)
        case 6: try decoder.decodeSingularInt64Field(value: &self.isUserAvailable)
        default: break
        }
      }
    }

    func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
      if !groupInfo.isEmpty { try visitor.visitRepeatedMessageField(value: groupInfo, fieldNumber: 1) }
      if let userInfo { try visitor.visitSingularMessageField(value: userInfo, fieldNumber: 2) }
      if !heartbeatInterval.isEmpty { try visitor.visitPackedInt32Field(value: heartbeatInterval, fieldNumber: 4) }
      if isUserAvailable != 0 { try visitor.visitSingularInt64Field(value: isUserAvailable, fieldNumber: 6) }
      try unknownFields.traverse(visitor: &visitor)
    }

    func isEqualTo(message: any SwiftProtobuf.Message) -> Bool {
      guard let other = message as? Self else { return false }
      return self == other
    }
  }

  var error: TiebaIM_Error? = nil
  var data: DataRes? = nil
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

// MARK: - CMD 202003: GetGroupMsg（拉取私信列表）

nonisolated struct TiebaIM_GetGroupMsgReqIdl: SwiftProtobuf.Message, Sendable, Hashable {
  static let protoMessageName: String = "protobuf.GetGroupMsg.GetGroupMsgReqIdl"

  nonisolated struct DataReq: SwiftProtobuf.Message, Sendable, Hashable {
    static let protoMessageName: String = "protobuf.GetGroupMsg.DataReq"

    var width: Int32 = 0
    var height: Int32 = 0
    var smallWidth: Int32 = 0
    var smallHeight: Int32 = 0
    var groupMids: [TiebaIM_GroupLastId] = []
    var gettype: String = ""
    var unknownFields = SwiftProtobuf.UnknownStorage()

    init() {}

    mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
      while let fieldNumber = try decoder.nextFieldNumber() {
        switch fieldNumber {
        case 1: try decoder.decodeSingularInt32Field(value: &self.width)
        case 2: try decoder.decodeSingularInt32Field(value: &self.height)
        case 3: try decoder.decodeSingularInt32Field(value: &self.smallWidth)
        case 4: try decoder.decodeSingularInt32Field(value: &self.smallHeight)
        case 6: try decoder.decodeRepeatedMessageField(value: &self.groupMids)
        case 7: try decoder.decodeSingularStringField(value: &self.gettype)
        default: break
        }
      }
    }

    func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
      if width != 0 { try visitor.visitSingularInt32Field(value: width, fieldNumber: 1) }
      if height != 0 { try visitor.visitSingularInt32Field(value: height, fieldNumber: 2) }
      if smallWidth != 0 { try visitor.visitSingularInt32Field(value: smallWidth, fieldNumber: 3) }
      if smallHeight != 0 { try visitor.visitSingularInt32Field(value: smallHeight, fieldNumber: 4) }
      if !groupMids.isEmpty { try visitor.visitRepeatedMessageField(value: groupMids, fieldNumber: 6) }
      if !gettype.isEmpty { try visitor.visitSingularStringField(value: gettype, fieldNumber: 7) }
      try unknownFields.traverse(visitor: &visitor)
    }

    func isEqualTo(message: any SwiftProtobuf.Message) -> Bool {
      guard let other = message as? Self else { return false }
      return self == other
    }
  }

  var cuid: String = ""
  var data: DataReq? = nil
  var unknownFields = SwiftProtobuf.UnknownStorage()

  init() {}

  mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
    while let fieldNumber = try decoder.nextFieldNumber() {
      switch fieldNumber {
      case 1: try decoder.decodeSingularStringField(value: &self.cuid)
      case 2: try decoder.decodeSingularMessageField(value: &self.data)
      default: break
      }
    }
  }

  func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
    if !cuid.isEmpty { try visitor.visitSingularStringField(value: cuid, fieldNumber: 1) }
    if let data { try visitor.visitSingularMessageField(value: data, fieldNumber: 2) }
    try unknownFields.traverse(visitor: &visitor)
  }

  func isEqualTo(message: any SwiftProtobuf.Message) -> Bool {
    guard let other = message as? Self else { return false }
    return self == other
  }
}

nonisolated struct TiebaIM_GetGroupMsgResIdl: SwiftProtobuf.Message, Sendable, Hashable {
  static let protoMessageName: String = "protobuf.GetGroupMsg.GetGroupMsgResIdl"

  nonisolated struct GroupMsg: SwiftProtobuf.Message, Sendable, Hashable {
    static let protoMessageName: String = "protobuf.GetGroupMsg.GroupMsg"

    var groupInfo: TiebaIM_GroupInfo? = nil
    var msgList: [TiebaIM_MsgInfo] = []
    var hasMore: Int32 = 0
    var unknownFields = SwiftProtobuf.UnknownStorage()

    init() {}

    mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
      while let fieldNumber = try decoder.nextFieldNumber() {
        switch fieldNumber {
        case 1: try decoder.decodeSingularMessageField(value: &self.groupInfo)
        case 2: try decoder.decodeRepeatedMessageField(value: &self.msgList)
        case 3: try decoder.decodeSingularInt32Field(value: &self.hasMore)
        default: break
        }
      }
    }

    func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
      if let groupInfo { try visitor.visitSingularMessageField(value: groupInfo, fieldNumber: 1) }
      if !msgList.isEmpty { try visitor.visitRepeatedMessageField(value: msgList, fieldNumber: 2) }
      if hasMore != 0 { try visitor.visitSingularInt32Field(value: hasMore, fieldNumber: 3) }
      try unknownFields.traverse(visitor: &visitor)
    }

    func isEqualTo(message: any SwiftProtobuf.Message) -> Bool {
      guard let other = message as? Self else { return false }
      return self == other
    }
  }

  nonisolated struct UserMsgs: SwiftProtobuf.Message, Sendable, Hashable {
    static let protoMessageName: String = "protobuf.GetGroupMsg.UserMsgs"

    var msgs: [TiebaIM_MsgInfo] = []
    var unknownFields = SwiftProtobuf.UnknownStorage()

    init() {}

    mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
      while let fieldNumber = try decoder.nextFieldNumber() {
        switch fieldNumber {
        case 1: try decoder.decodeRepeatedMessageField(value: &self.msgs)
        default: break
        }
      }
    }

    func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
      if !msgs.isEmpty { try visitor.visitRepeatedMessageField(value: msgs, fieldNumber: 1) }
      try unknownFields.traverse(visitor: &visitor)
    }

    func isEqualTo(message: any SwiftProtobuf.Message) -> Bool {
      guard let other = message as? Self else { return false }
      return self == other
    }
  }

  nonisolated struct DataRes: SwiftProtobuf.Message, Sendable, Hashable {
    static let protoMessageName: String = "protobuf.GetGroupMsg.DataRes"

    var groupMsg: [GroupMsg] = []
    var userMsg: UserMsgs? = nil
    var unknownFields = SwiftProtobuf.UnknownStorage()

    init() {}

    mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
      while let fieldNumber = try decoder.nextFieldNumber() {
        switch fieldNumber {
        case 1: try decoder.decodeRepeatedMessageField(value: &self.groupMsg)
        case 3: try decoder.decodeSingularMessageField(value: &self.userMsg)
        default: break
        }
      }
    }

    func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
      if !groupMsg.isEmpty { try visitor.visitRepeatedMessageField(value: groupMsg, fieldNumber: 1) }
      if let userMsg { try visitor.visitSingularMessageField(value: userMsg, fieldNumber: 3) }
      try unknownFields.traverse(visitor: &visitor)
    }

    func isEqualTo(message: any SwiftProtobuf.Message) -> Bool {
      guard let other = message as? Self else { return false }
      return self == other
    }
  }

  var error: TiebaIM_Error? = nil
  var data: DataRes? = nil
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

// MARK: - CMD 205001: CommitPersonalMsg（发送文本/表情/图片私信）

nonisolated struct TiebaIM_CommitPersonalMsgReqIdl: SwiftProtobuf.Message, Sendable, Hashable {
  static let protoMessageName: String = "protobuf.CommitPersonalMsg.CommitPersonalMsgReqIdl"

  nonisolated struct DataReq: SwiftProtobuf.Message, Sendable, Hashable {
    static let protoMessageName: String = "protobuf.CommitPersonalMsg.DataReq"

    var groupId: Int64 = 0
    var toUid: Int64 = 0
    var msgType: Int32 = 0
    var content: String = ""
    var duration: Int32 = 0
    var recordId: Int64 = 0
    var toUserType: Int32 = 0
    var unknownFields = SwiftProtobuf.UnknownStorage()

    init() {}

    mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
      while let fieldNumber = try decoder.nextFieldNumber() {
        switch fieldNumber {
        case 1: try decoder.decodeSingularInt64Field(value: &self.groupId)
        case 2: try decoder.decodeSingularInt64Field(value: &self.toUid)
        case 3: try decoder.decodeSingularInt32Field(value: &self.msgType)
        case 4: try decoder.decodeSingularStringField(value: &self.content)
        case 5: try decoder.decodeSingularInt32Field(value: &self.duration)
        case 6: try decoder.decodeSingularInt64Field(value: &self.recordId)
        case 7: try decoder.decodeSingularInt32Field(value: &self.toUserType)
        default: break
        }
      }
    }

    func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
      if groupId != 0 { try visitor.visitSingularInt64Field(value: groupId, fieldNumber: 1) }
      if toUid != 0 { try visitor.visitSingularInt64Field(value: toUid, fieldNumber: 2) }
      if msgType != 0 { try visitor.visitSingularInt32Field(value: msgType, fieldNumber: 3) }
      if !content.isEmpty { try visitor.visitSingularStringField(value: content, fieldNumber: 4) }
      if duration != 0 { try visitor.visitSingularInt32Field(value: duration, fieldNumber: 5) }
      if recordId != 0 { try visitor.visitSingularInt64Field(value: recordId, fieldNumber: 6) }
      if toUserType != 0 { try visitor.visitSingularInt32Field(value: toUserType, fieldNumber: 7) }
      try unknownFields.traverse(visitor: &visitor)
    }

    func isEqualTo(message: any SwiftProtobuf.Message) -> Bool {
      guard let other = message as? Self else { return false }
      return self == other
    }
  }

  var data: DataReq? = nil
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

nonisolated struct TiebaIM_CommitPersonalMsgResIdl: SwiftProtobuf.Message, Sendable, Hashable {
  static let protoMessageName: String = "protobuf.CommitPersonalMsg.CommitPersonalMsgResIdl"

  nonisolated struct DataRes: SwiftProtobuf.Message, Sendable, Hashable {
    static let protoMessageName: String = "protobuf.CommitPersonalMsg.DataRes"

    var msgId: Int64 = 0
    var groupId: Int64 = 0
    var recordId: Int64 = 0
    var toUid: Int64 = 0
    var toUserType: Int32 = 0
    var blockInfo: TiebaIM_BlockInfo? = nil
    var unknownFields = SwiftProtobuf.UnknownStorage()

    init() {}

    mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
      while let fieldNumber = try decoder.nextFieldNumber() {
        switch fieldNumber {
        case 1: try decoder.decodeSingularInt64Field(value: &self.msgId)
        case 2: try decoder.decodeSingularInt64Field(value: &self.groupId)
        case 3: try decoder.decodeSingularInt64Field(value: &self.recordId)
        case 4: try decoder.decodeSingularInt64Field(value: &self.toUid)
        case 5: try decoder.decodeSingularInt32Field(value: &self.toUserType)
        case 6: try decoder.decodeSingularMessageField(value: &self.blockInfo)
        default: break
        }
      }
    }

    func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
      if msgId != 0 { try visitor.visitSingularInt64Field(value: msgId, fieldNumber: 1) }
      if groupId != 0 { try visitor.visitSingularInt64Field(value: groupId, fieldNumber: 2) }
      if recordId != 0 { try visitor.visitSingularInt64Field(value: recordId, fieldNumber: 3) }
      if toUid != 0 { try visitor.visitSingularInt64Field(value: toUid, fieldNumber: 4) }
      if toUserType != 0 { try visitor.visitSingularInt32Field(value: toUserType, fieldNumber: 5) }
      if let blockInfo { try visitor.visitSingularMessageField(value: blockInfo, fieldNumber: 6) }
      try unknownFields.traverse(visitor: &visitor)
    }

    func isEqualTo(message: any SwiftProtobuf.Message) -> Bool {
      guard let other = message as? Self else { return false }
      return self == other
    }
  }

  var error: TiebaIM_Error? = nil
  var data: DataRes? = nil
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

// MARK: - CMD 205006: CommitReceivedPmsg（上报私信已读）

nonisolated struct TiebaIM_CommitReceivedPmsgReqIdl: SwiftProtobuf.Message, Sendable, Hashable {
  static let protoMessageName: String = "protobuf.CommitReceivedPmsg.CommitReceivedPmsgReqIdl"

  nonisolated struct DataReq: SwiftProtobuf.Message, Sendable, Hashable {
    static let protoMessageName: String = "protobuf.CommitReceivedPmsg.DataReq"

    var groupId: Int64 = 0
    var toUid: Int64 = 0
    var msgType: Int32 = 0
    var msgId: Int64 = 0
    var toUserType: Int32 = 0
    var unknownFields = SwiftProtobuf.UnknownStorage()

    init() {}

    mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
      while let fieldNumber = try decoder.nextFieldNumber() {
        switch fieldNumber {
        case 1: try decoder.decodeSingularInt64Field(value: &self.groupId)
        case 2: try decoder.decodeSingularInt64Field(value: &self.toUid)
        case 3: try decoder.decodeSingularInt32Field(value: &self.msgType)
        case 4: try decoder.decodeSingularInt64Field(value: &self.msgId)
        case 5: try decoder.decodeSingularInt32Field(value: &self.toUserType)
        default: break
        }
      }
    }

    func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
      if groupId != 0 { try visitor.visitSingularInt64Field(value: groupId, fieldNumber: 1) }
      if toUid != 0 { try visitor.visitSingularInt64Field(value: toUid, fieldNumber: 2) }
      if msgType != 0 { try visitor.visitSingularInt32Field(value: msgType, fieldNumber: 3) }
      if msgId != 0 { try visitor.visitSingularInt64Field(value: msgId, fieldNumber: 4) }
      if toUserType != 0 { try visitor.visitSingularInt32Field(value: toUserType, fieldNumber: 5) }
      try unknownFields.traverse(visitor: &visitor)
    }

    func isEqualTo(message: any SwiftProtobuf.Message) -> Bool {
      guard let other = message as? Self else { return false }
      return self == other
    }
  }

  var data: DataReq? = nil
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

nonisolated struct TiebaIM_CommitReceivedPmsgResIdl: SwiftProtobuf.Message, Sendable, Hashable {
  static let protoMessageName: String = "protobuf.CommitReceivedPmsg.CommitReceivedPmsgResIdl"

  nonisolated struct DataRes: SwiftProtobuf.Message, Sendable, Hashable {
    static let protoMessageName: String = "protobuf.CommitReceivedPmsg.DataRes"

    var readMsgId: Int64 = 0
    var groupId: Int64 = 0
    var toUid: Int64 = 0
    var toUserType: Int32 = 0
    var unknownFields = SwiftProtobuf.UnknownStorage()

    init() {}

    mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
      while let fieldNumber = try decoder.nextFieldNumber() {
        switch fieldNumber {
        case 1: try decoder.decodeSingularInt64Field(value: &self.readMsgId)
        case 2: try decoder.decodeSingularInt64Field(value: &self.groupId)
        case 3: try decoder.decodeSingularInt64Field(value: &self.toUid)
        case 4: try decoder.decodeSingularInt32Field(value: &self.toUserType)
        default: break
        }
      }
    }

    func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
      if readMsgId != 0 { try visitor.visitSingularInt64Field(value: readMsgId, fieldNumber: 1) }
      if groupId != 0 { try visitor.visitSingularInt64Field(value: groupId, fieldNumber: 2) }
      if toUid != 0 { try visitor.visitSingularInt64Field(value: toUid, fieldNumber: 3) }
      if toUserType != 0 { try visitor.visitSingularInt32Field(value: toUserType, fieldNumber: 4) }
      try unknownFields.traverse(visitor: &visitor)
    }

    func isEqualTo(message: any SwiftProtobuf.Message) -> Bool {
      guard let other = message as? Self else { return false }
      return self == other
    }
  }

  var error: TiebaIM_Error? = nil
  var data: DataRes? = nil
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

// MARK: - CMD 202006: PushNotify（服务端实时推送）

nonisolated struct TiebaIM_PushNotifyResIdl: SwiftProtobuf.Message, Sendable, Hashable {
  static let protoMessageName: String = "protobuf.PushNotify.PushNotifyResIdl"

  nonisolated struct PusherMsg: SwiftProtobuf.Message, Sendable, Hashable {
    static let protoMessageName: String = "protobuf.PushNotify.PusherMsg"

    var cmd: Int32 = 0
    var data: TiebaIM_PusherMsgInfo? = nil
    var unknownFields = SwiftProtobuf.UnknownStorage()

    init() {}

    mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
      while let fieldNumber = try decoder.nextFieldNumber() {
        switch fieldNumber {
        case 1: try decoder.decodeSingularInt32Field(value: &self.cmd)
        case 2: try decoder.decodeSingularMessageField(value: &self.data)
        default: break
        }
      }
    }

    func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
      if cmd != 0 { try visitor.visitSingularInt32Field(value: cmd, fieldNumber: 1) }
      if let data { try visitor.visitSingularMessageField(value: data, fieldNumber: 2) }
      try unknownFields.traverse(visitor: &visitor)
    }

    func isEqualTo(message: any SwiftProtobuf.Message) -> Bool {
      guard let other = message as? Self else { return false }
      return self == other
    }
  }

  var pushTime: Int64 = 0
  var multiMsg: [PusherMsg] = []
  var unknownFields = SwiftProtobuf.UnknownStorage()

  init() {}

  mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
    while let fieldNumber = try decoder.nextFieldNumber() {
      switch fieldNumber {
      case 1: try decoder.decodeSingularInt64Field(value: &self.pushTime)
      case 2: try decoder.decodeRepeatedMessageField(value: &self.multiMsg)
      default: break
      }
    }
  }

  func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
    if pushTime != 0 { try visitor.visitSingularInt64Field(value: pushTime, fieldNumber: 1) }
    if !multiMsg.isEmpty { try visitor.visitRepeatedMessageField(value: multiMsg, fieldNumber: 2) }
    try unknownFields.traverse(visitor: &visitor)
  }

  func isEqualTo(message: any SwiftProtobuf.Message) -> Bool {
    guard let other = message as? Self else { return false }
    return self == other
  }
}
