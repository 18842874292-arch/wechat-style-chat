//
//  Models.swift
//  数据结构：消息、会话、好友、好友申请、朋友圈、个人资料
//

import Foundation

enum MessageSender: String, Codable, Hashable {
    case me
    case other
    case system
}

enum MessageKind: String, Codable, Hashable {
    case text
    case image
    case voice
    case system
}

struct Message: Identifiable, Codable, Hashable {
    var id = UUID()
    var kind: MessageKind = .text
    var text: String = ""
    var media: String = ""          // 图片或语音的文件名（存在 Documents/Media 下）
    var duration: Double = 0        // 语音时长（秒）
    var sender: MessageSender = .other
    var time = Date()

    var isMine: Bool { sender == .me }
}

struct Conversation: Identifiable, Codable, Hashable {
    var id = UUID()
    var title: String
    var avatarIndex: Int
    var isGroup: Bool = false
    var friendWeChatID: String = ""
    var messages: [Message] = []
    var unread: Int = 0
    var isPinned: Bool = false
    var isMuted: Bool = false

    // 以下均为可选，旧版 state.json 缺字段也能正常解码
    var avatarImage: String? = nil       // 自定义头像文件名（Documents/Media）
    var signature: String? = nil         // 对方个性签名 / 备注
    var backgroundImage: String? = nil   // 本会话聊天背景图文件名
    var backgroundHex: String? = nil     // 本会话聊天背景纯色（#RRGGBB）
    var bubbleThemeID: String? = nil     // 本会话单独的气泡主题

    var lastTime: Date { messages.last?.time ?? .distantPast }

    var previewText: String {
        guard let last = messages.last else { return "" }
        switch last.kind {
        case .image:
            return "[图片]"
        case .voice:
            return "[语音] \(Int(last.duration.rounded()))″"
        default:
            return last.text
        }
    }
}

struct Friend: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var wechatID: String
    var phone: String = ""
    var avatarIndex: Int
    var region: String = "辽宁 大连"
    var avatarImage: String? = nil
    var signature: String? = nil
}

enum RequestStatus: String, Codable, Hashable {
    case pending
    case accepted
    case rejected
}

struct FriendRequest: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var wechatID: String
    var avatarIndex: Int
    var message: String
    var time = Date()
    var status: RequestStatus = .pending
    var avatarImage: String? = nil
}

struct Moment: Identifiable, Codable, Hashable {
    var id = UUID()
    var author: String
    var avatarIndex: Int
    var text: String
    var media: String = ""
    var time = Date()
    var likes: Int = 0
    var likedByMe: Bool = false
    var avatarImage: String? = nil
    var linkURL: String? = nil
}

struct FriendCandidate: Identifiable, Hashable {
    var id: String { wechatID }
    var name: String
    var wechatID: String
    var phone: String
    var avatarIndex: Int
}

struct MeProfile: Codable, Hashable {
    var name: String = "我"
    var wechatID: String = "wxid_18842874292"
    var avatarIndex: Int = 6
    var signature: String = "记录一下生活"
    var region: String = "辽宁 大连"
    var avatarImage: String? = nil
}

struct IdentifiedImage: Identifiable {
    let id = UUID()
    let name: String
}
