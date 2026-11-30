//
//  Store.swift
//  本地数据仓库：会话、消息、好友、申请、朋友圈、个人资料（保存在 Documents/state.json）
//

import SwiftUI
import UIKit

@MainActor
final class ChatStore: ObservableObject {
    @Published var me = MeProfile()
    @Published var friends: [Friend] = []
    @Published var requests: [FriendRequest] = []
    @Published var conversations: [Conversation] = []
    @Published var moments: [Moment] = []

    @Published var typingIDs: Set<UUID> = []
    @Published var activeConversationID: UUID?

    private var replyTasks: [UUID: Task<Void, Never>] = [:]
    private var aiTasks: [UUID: Task<Void, Never>] = [:]
    private let stateURL: URL

    init() {
        stateURL = MediaStore.docs.appendingPathComponent("state.json")
        if !load() {
            seed()
        }
        ensureAIConversation()
    }

    // MARK: 统计

    var totalUnread: Int {
        conversations.filter { !$0.isMuted }.reduce(0) { $0 + $1.unread }
    }

    var pendingRequestCount: Int {
        requests.filter { $0.status == .pending }.count
    }

    var sortedConversations: [Conversation] {
        conversations.sorted { lhs, rhs in
            if lhs.isPinned != rhs.isPinned { return lhs.isPinned }
            return lhs.lastTime > rhs.lastTime
        }
    }

    var groupConversations: [Conversation] {
        conversations.filter { $0.isGroup }
    }

    func conversation(id: UUID) -> Conversation? {
        conversations.first { $0.id == id }
    }

    // MARK: 消息

    func sendText(_ text: String, to id: UUID) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        append(Message(kind: .text, text: trimmed, sender: .me), to: id)
        scheduleReply(for: id, kind: .text)
    }

    func sendImage(_ image: UIImage, to id: UUID) {
        let fileName = MediaStore.save(image)
        append(Message(kind: .image, media: fileName, sender: .me), to: id)
        scheduleReply(for: id, kind: .image)
    }

    /// 相册原图字节直存，不二次压缩（1.8：修发图变糊）
    func sendImageData(_ data: Data, to id: UUID) {
        let fileName = MediaStore.saveData(data)
        append(Message(kind: .image, media: fileName, sender: .me), to: id)
        scheduleReply(for: id, kind: .image)
    }

    func sendVoice(url: URL, duration: Double, to id: UUID) {
        let fileName = MediaStore.saveAudio(from: url)
        append(Message(kind: .voice, media: fileName, duration: duration, sender: .me), to: id)
        scheduleReply(for: id, kind: .voice)
    }

    func append(_ message: Message, to id: UUID) {
        guard let index = conversations.firstIndex(where: { $0.id == id }) else { return }
        conversations[index].messages.append(message)
        if message.sender == .other, activeConversationID != id, !conversations[index].isMuted {
            conversations[index].unread += 1
        }
        save()
    }

    private func scheduleReply(for id: UUID, kind: MessageKind) {
        replyTasks[id]?.cancel()
        guard let index = conversations.firstIndex(where: { $0.id == id }),
              !conversations[index].isGroup else { return }

        typingIDs.insert(id)
        replyTasks[id] = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard let self, !Task.isCancelled else { return }
            self.typingIDs.remove(id)
            guard self.conversations.contains(where: { $0.id == id }) else { return }

            let reply: String
            switch kind {
            case .image:
                reply = ["好看！", "这照片拍得不错", "在哪拍的？"][Int.random(in: 0..<3)]
            case .voice:
                reply = ["听到了哈哈", "声音还挺清楚"].randomElement() ?? "听到了"
            default:
                reply = Self.replies.randomElement() ?? "收到"
            }
            self.append(Message(kind: .text, text: reply, sender: .other), to: id)
        }
    }

    private static let replies = [
        "收到，我看看",
        "哈哈哈可以",
        "稍等我一下，马上回复你",
        "这个想法不错，回头细聊",
        "OK，没问题",
        "在忙，晚点说～",
        "嗯嗯，你说得对",
        "好，那就这样定了 👍"
    ]

    // MARK: AI 伴侣（AstrBot）

    static let aiWeChatID = "astrbot"

    var aiConversation: Conversation? {
        conversations.first { !$0.isGroup && $0.friendWeChatID == Self.aiWeChatID }
    }

    @discardableResult
    func ensureAIConversation() -> UUID {
        if let existing = aiConversation { return existing.id }
        var conversation = Conversation(title: "小鱼", avatarIndex: 6, friendWeChatID: Self.aiWeChatID)
        conversation.isPinned = true
        conversation.signature = "你的 AI 伴侣"
        conversation.messages = [
            Message(kind: .system,
                    text: "这里接的是你自己的 AstrBot，人格「小鱼」",
                    sender: .system,
                    time: Date())
        ]
        conversations.append(conversation)
        save()
        return conversation.id
    }

    func isAIConversation(_ id: UUID) -> Bool {
        conversation(id: id)?.friendWeChatID == Self.aiWeChatID
    }

    func sendAIText(_ text: String, to id: UUID, service: AstrBotService) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        guard let index = conversations.firstIndex(where: { $0.id == id }) else { return }

        conversations[index].messages.append(Message(kind: .text, text: trimmed, sender: .me))
        save()

        aiTasks[id]?.cancel()
        typingIDs.insert(id)

        aiTasks[id] = Task { [weak self] in
            guard let self else { return }
            // 1.8：小鱼的一段话 = 一个气泡。流式增量先喂给"正在打"的气泡，
            // 收到 segment（一段完结）就定格，剩下的分段按说话节奏逐条补发。
            var streamingID: UUID?
            var pending: [String] = []
            var failed: String?
            var receivedAny = false

            @MainActor func appendBubble(_ text: String) -> UUID {
                let message = Message(kind: .text, text: text, sender: .other)
                if let ci = self.conversations.firstIndex(where: { $0.id == id }) {
                    self.conversations[ci].messages.append(message)
                }
                return message.id
            }

            @MainActor func pumpPending() async {
                while !pending.isEmpty {
                    let next = pending.removeFirst()
                    self.typingIDs.insert(id)
                    let delay = min(2.4, max(0.7, Double(next.count) * 0.04))
                    try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                    self.typingIDs.remove(id)
                    if Task.isCancelled { return }
                    _ = appendBubble(next)
                    self.save()
                }
            }

            do {
                for try await event in service.send(text: trimmed) {
                    if Task.isCancelled { break }
                    switch event {
                    case .delta(let chunk):
                        self.typingIDs.remove(id)
                        receivedAny = true
                        if let sid = streamingID {
                            if let ci = self.conversations.firstIndex(where: { $0.id == id }),
                               let mi = self.conversations[ci].messages.firstIndex(where: { $0.id == sid }) {
                                self.conversations[ci].messages[mi].text += chunk
                            }
                        } else {
                            streamingID = appendBubble(chunk)
                        }
                    case .segment(let full):
                        self.typingIDs.remove(id)
                        receivedAny = true
                        let pieces = Self.splitReply(full)
                        if let sid = streamingID {
                            self.updateMessage(sid, in: id, text: pieces.first ?? full)
                            streamingID = nil
                            pending.append(contentsOf: pieces.dropFirst())
                        } else if let first = pieces.first {
                            _ = appendBubble(first)
                            pending.append(contentsOf: pieces.dropFirst())
                        }
                        await pumpPending()
                    case .image(let filename):
                        // 小鱼发来图片/表情包：先把没发完的文字气泡按节奏发完，再下载图片
                        self.typingIDs.remove(id)
                        receivedAny = true
                        streamingID = nil
                        await pumpPending()
                        if let data = try? await service.fetchFile(named: filename),
                           UIImage(data: data) != nil {
                            let name = MediaStore.saveData(data)
                            self.append(Message(kind: .image, media: name, sender: .other), to: id)
                        } else {
                            _ = appendBubble("[图片没取回来：\(filename)，Key 可能缺 file 权限]")
                            self.save()
                        }
                    }
                }
            } catch {
                failed = error.localizedDescription
            }

            if Task.isCancelled { return }

            await pumpPending()

            if let failed {
                if let sid = streamingID {
                    if let ci = self.conversations.firstIndex(where: { $0.id == id }),
                       let mi = self.conversations[ci].messages.firstIndex(where: { $0.id == sid }) {
                        let old = self.conversations[ci].messages[mi].text
                        self.conversations[ci].messages[mi].text =
                            old.isEmpty ? "（连不上 AstrBot）\(failed)" : old + "\n\n［连接中断：\(failed)］"
                    }
                } else {
                    _ = appendBubble("（连不上 AstrBot）\(failed)")
                }
            } else if !receivedAny {
                _ = appendBubble("（小鱼这次没说出话来）")
            }

            self.typingIDs.remove(id)
            if let index = self.conversations.firstIndex(where: { $0.id == id }),
               self.activeConversationID != id,
               !self.conversations[index].isMuted {
                self.conversations[index].unread += 1
            }
            self.save()
        }
    }

    /// 把小鱼的一整段回复拆成多条气泡：换行必断；段内按句末标点断，
    /// 太碎的句子会黏回上一条，避免一个字一个泡。
    static func splitReply(_ raw: String) -> [String] {
        let paragraphs = raw
            .components(separatedBy: "\n\n")
            .flatMap { $0.components(separatedBy: "\n") }
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        var pieces: [String] = []
        for para in paragraphs {
            var sentences: [String] = []
            var current = ""
            for ch in para {
                current.append(ch)
                if "。！？…；~".contains(ch) {
                    sentences.append(current)
                    current = ""
                }
            }
            if !current.isEmpty { sentences.append(current) }
            if sentences.isEmpty { sentences = [para] }

            var merged: [String] = []
            for sentence in sentences {
                if let last = merged.last, last.count < 14 || sentence.count < 6 {
                    merged[merged.count - 1] = last + sentence
                } else {
                    merged.append(sentence)
                }
            }
            pieces.append(contentsOf: merged)
        }

        if pieces.isEmpty { pieces = [raw] }
        return pieces
    }

    func updateMessage(_ messageID: UUID, in conversationID: UUID, text: String) {
        guard let ci = conversations.firstIndex(where: { $0.id == conversationID }),
              let mi = conversations[ci].messages.firstIndex(where: { $0.id == messageID }) else { return }
        conversations[ci].messages[mi].text = text
    }

    func markRead(_ id: UUID) {
        guard let index = conversations.firstIndex(where: { $0.id == id }),
              conversations[index].unread != 0 else { return }
        conversations[index].unread = 0
        save()
    }

    func togglePin(_ id: UUID) {
        guard let index = conversations.firstIndex(where: { $0.id == id }) else { return }
        conversations[index].isPinned.toggle()
        save()
    }

    func toggleMute(_ id: UUID) {
        guard let index = conversations.firstIndex(where: { $0.id == id }) else { return }
        conversations[index].isMuted.toggle()
        save()
    }

    func clearMessages(_ id: UUID) {
        guard let index = conversations.firstIndex(where: { $0.id == id }) else { return }
        conversations[index].messages.removeAll()
        conversations[index].unread = 0
        save()
    }

    func deleteConversation(_ id: UUID) {
        replyTasks[id]?.cancel()
        replyTasks[id] = nil
        aiTasks[id]?.cancel()
        aiTasks[id] = nil
        typingIDs.remove(id)
        conversations.removeAll { $0.id == id }
        save()
    }

    func deleteMessage(_ id: UUID, in conversationID: UUID) {
        guard let index = conversations.firstIndex(where: { $0.id == conversationID }) else { return }
        conversations[index].messages.removeAll { $0.id == id }
        save()
    }

    // MARK: 好友

    func conversationID(for friend: Friend) -> UUID {
        if let existing = conversations.first(where: { !$0.isGroup && $0.friendWeChatID == friend.wechatID }) {
            return existing.id
        }
        var conversation = Conversation(title: friend.name,
                                        avatarIndex: friend.avatarIndex,
                                        friendWeChatID: friend.wechatID)
        conversation.messages = [
            Message(kind: .system,
                    text: "你们已经是好友了，开始聊天吧",
                    sender: .system,
                    time: Date())
        ]
        conversations.append(conversation)
        save()
        return conversation.id
    }

    func searchCandidates(_ keyword: String) -> [FriendCandidate] {
        let trimmed = keyword.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty else { return [] }
        return Self.candidatePool.filter { candidate in
            guard !friends.contains(where: { $0.wechatID == candidate.wechatID }) else { return false }
            return candidate.name.lowercased().contains(trimmed)
                || candidate.wechatID.lowercased().contains(trimmed)
                || candidate.phone.contains(trimmed)
        }
    }

    func requestFriend(_ candidate: FriendCandidate) {
        guard !friends.contains(where: { $0.wechatID == candidate.wechatID }) else { return }
        guard !requests.contains(where: { $0.wechatID == candidate.wechatID && $0.status == .pending }) else { return }

        requests.insert(FriendRequest(name: candidate.name,
                                      wechatID: candidate.wechatID,
                                      avatarIndex: candidate.avatarIndex,
                                      message: "我是\(candidate.name)",
                                      time: Date(),
                                      status: .pending),
                        at: 0)
        save()

        // 演示：5 秒后模拟对方通过你的好友申请
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            guard let self else { return }
            if let request = self.requests.first(where: { $0.wechatID == candidate.wechatID && $0.status == .pending }) {
                self.accept(request)
            }
        }
    }

    func accept(_ request: FriendRequest) {
        guard let index = requests.firstIndex(where: { $0.id == request.id }) else { return }
        requests[index].status = .accepted

        guard !friends.contains(where: { $0.wechatID == request.wechatID }) else {
            save()
            return
        }

        let friend = Friend(name: request.name,
                            wechatID: request.wechatID,
                            phone: "",
                            avatarIndex: request.avatarIndex,
                            region: "辽宁 大连")
        friends.append(friend)

        var conversation = Conversation(title: friend.name,
                                        avatarIndex: friend.avatarIndex,
                                        friendWeChatID: friend.wechatID)
        conversation.messages = [
            Message(kind: .system,
                    text: "我通过了你的朋友验证请求，现在我们可以开始聊天了",
                    sender: .system,
                    time: Date())
        ]
        conversations.append(conversation)
        save()

        // 对方先打招呼
        let id = conversation.id
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            guard let self else { return }
            self.typingIDs.insert(id)
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            self.typingIDs.remove(id)
            guard self.conversations.contains(where: { $0.id == id }) else { return }
            self.append(Message(kind: .text, text: "嗨，很高兴认识你～", sender: .other), to: id)
        }
    }

    func reject(_ request: FriendRequest) {
        guard let index = requests.firstIndex(where: { $0.id == request.id }) else { return }
        requests[index].status = .rejected
        save()
    }

    func deleteFriend(_ friend: Friend) {
        friends.removeAll { $0.id == friend.id }
        for conversation in conversations where !conversation.isGroup && conversation.friendWeChatID == friend.wechatID {
            replyTasks[conversation.id]?.cancel()
            typingIDs.remove(conversation.id)
        }
        conversations.removeAll { !$0.isGroup && $0.friendWeChatID == friend.wechatID }
        save()
    }

    func updateProfile(name: String, signature: String, avatarImage: String? = nil, useNewAvatar: Bool = false) {
        me.name = name
        me.signature = signature
        if useNewAvatar {
            me.avatarImage = avatarImage
        }
        save()
    }

    /// 改「对方」的资料：昵称、签名、头像（头像只有主动更换时才覆盖）
    func updatePeer(id: UUID, title: String, signature: String,
                    avatarImage: String? = nil, useNewAvatar: Bool = false) {
        guard let index = conversations.firstIndex(where: { $0.id == id }) else { return }
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { conversations[index].title = trimmed }
        conversations[index].signature = signature
        if useNewAvatar {
            conversations[index].avatarImage = avatarImage
        }

        // 如果这个会话对应通讯录里的好友，一起同步
        let wxid = conversations[index].friendWeChatID
        if let friendIndex = friends.firstIndex(where: { $0.wechatID == wxid }) {
            if !trimmed.isEmpty { friends[friendIndex].name = trimmed }
            friends[friendIndex].signature = signature
            if useNewAvatar { friends[friendIndex].avatarImage = avatarImage }
        }
        save()
    }

    // MARK: 聊天背景

    func setBackground(id: UUID, hex: String?, image: String?) {
        guard let index = conversations.firstIndex(where: { $0.id == id }) else { return }
        conversations[index].backgroundHex = hex
        conversations[index].backgroundImage = image
        save()
    }

    func clearBackground(id: UUID) {
        setBackground(id: id, hex: nil, image: nil)
    }

    func setBubbleTheme(id: UUID, themeID: String?) {
        guard let index = conversations.firstIndex(where: { $0.id == id }) else { return }
        conversations[index].bubbleThemeID = themeID
        save()
    }

    // MARK: 朋友圈

    func postMoment(text: String, image: UIImage?) {
        var media = ""
        if let image {
            media = MediaStore.save(image)
        }
        let moment = Moment(author: me.name,
                            avatarIndex: me.avatarIndex,
                            text: text,
                            media: media,
                            time: Date())
        moments.insert(moment, at: 0)
        save()
    }

    func toggleLike(_ moment: Moment) {
        guard let index = moments.firstIndex(where: { $0.id == moment.id }) else { return }
        moments[index].likedByMe.toggle()
        moments[index].likes += moments[index].likedByMe ? 1 : -1
        if moments[index].likes < 0 { moments[index].likes = 0 }
        save()
    }

    // MARK: 设置

    func clearAllChats() {
        for task in replyTasks.values { task.cancel() }
        for task in aiTasks.values { task.cancel() }
        replyTasks.removeAll()
        aiTasks.removeAll()
        typingIDs.removeAll()
        conversations.removeAll()
        save()
    }

    func resetDemoData() {
        friends = []
        requests = []
        conversations = []
        moments = []
        me = MeProfile()
        seed()
        ensureAIConversation()
    }

    // MARK: 持久化

    func exportSnapshot() -> ChatSnapshot {
        ChatSnapshot(me: me,
                     friends: friends,
                     requests: requests,
                     conversations: conversations,
                     moments: moments)
    }

    func applySnapshot(_ snapshot: ChatSnapshot) {
        for task in replyTasks.values { task.cancel() }
        for task in aiTasks.values { task.cancel() }
        replyTasks.removeAll()
        aiTasks.removeAll()
        typingIDs.removeAll()

        me = snapshot.me
        friends = snapshot.friends
        requests = snapshot.requests
        conversations = snapshot.conversations
        moments = snapshot.moments
        save()
        ensureAIConversation()
    }

    @discardableResult
    private func load() -> Bool {
        guard let data = try? Data(contentsOf: stateURL) else { return false }
        guard let snapshot = try? JSONDecoder().decode(ChatSnapshot.self, from: data) else { return false }
        me = snapshot.me
        friends = snapshot.friends
        requests = snapshot.requests
        conversations = snapshot.conversations
        moments = snapshot.moments
        return true
    }

    private func save() {
        let snapshot = ChatSnapshot(me: me,
                                    friends: friends,
                                    requests: requests,
                                    conversations: conversations,
                                    moments: moments)
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        try? data.write(to: stateURL, options: .atomic)
    }

    // MARK: 初始数据

    private static let candidatePool: [FriendCandidate] = [
        FriendCandidate(name: "张伟", wechatID: "zhangwei_88", phone: "13812340001", avatarIndex: 5),
        FriendCandidate(name: "李雷", wechatID: "lilei_1999", phone: "13812340002", avatarIndex: 1),
        FriendCandidate(name: "韩梅梅", wechatID: "hanmeimei_00", phone: "13812340003", avatarIndex: 3),
        FriendCandidate(name: "Anna", wechatID: "anna_hello", phone: "13812340004", avatarIndex: 4),
        FriendCandidate(name: "王强", wechatID: "wangqiang_77", phone: "13812340005", avatarIndex: 0),
        FriendCandidate(name: "小明", wechatID: "xiaoming_2024", phone: "13812340006", avatarIndex: 2)
    ]

    private func seed() {
        let now = Date()

        func text(_ content: String, _ sender: MessageSender, _ minutesAgo: Double) -> Message {
            Message(kind: .text,
                    text: content,
                    sender: sender,
                    time: now.addingTimeInterval(-minutesAgo * 60))
        }

        friends = [
            Friend(name: "小雅", wechatID: "xiaoya_0512", phone: "138****6688", avatarIndex: 0),
            Friend(name: "妈妈", wechatID: "mama_1980", phone: "139****2321", avatarIndex: 2),
            Friend(name: "陈工", wechatID: "chengong_dev", phone: "137****9012", avatarIndex: 1),
            Friend(name: "李雷", wechatID: "lilei_1999", phone: "136****7788", avatarIndex: 4)
        ]

        requests = [
            FriendRequest(name: "张伟",
                          wechatID: "zhangwei_88",
                          avatarIndex: 5,
                          message: "我是张伟，通过一下",
                          time: now.addingTimeInterval(-3600),
                          status: .pending),
            FriendRequest(name: "Anna",
                          wechatID: "anna_hello",
                          avatarIndex: 3,
                          message: "你好，我是 Anna，上次活动见过",
                          time: now.addingTimeInterval(-7200),
                          status: .pending)
        ]

        let demoImageName = MediaStore.makeDemoImage()

        var groupChat = Conversation(title: "产品设计群", avatarIndex: 1, isGroup: true)
        groupChat.isPinned = true
        groupChat.unread = 2
        groupChat.messages = [
            text("周会改到明早十点，记得把原型带上", .other, 620),
            text("好的，我今晚整理完发群里", .me, 600),
            text("设计稿我看过了，首页那块留白再大一点会更好看", .other, 58),
            text("收到，明天调整一版", .me, 42),
            text("辛苦啦 🙏", .other, 30)
        ]

        var yaya = Conversation(title: "小雅", avatarIndex: 0, friendWeChatID: "xiaoya_0512")
        yaya.unread = 1
        yaya.messages = [
            text("在干嘛呢", .other, 240),
            text("刚下班，在地铁上", .me, 232),
            Message(kind: .image,
                    media: demoImageName,
                    sender: .other,
                    time: now.addingTimeInterval(-60 * 60)),
            text("周末一起去看展吗，798 那边有个新展，听说布展挺用心的", .other, 20),
            text("下午两点吧，我提前买票", .other, 6)
        ]

        var mama = Conversation(title: "妈妈", avatarIndex: 2, friendWeChatID: "mama_1980")
        mama.messages = [
            text("吃饭了没有", .other, 180),
            text("吃了，今天加班到八点", .me, 170),
            text("别老熬夜，早点睡", .other, 165)
        ]

        var cheng = Conversation(title: "陈工", avatarIndex: 1, friendWeChatID: "chengong_dev")
        cheng.isMuted = true
        cheng.messages = [
            text("接口文档更新了，你拉一下最新分支", .other, 300),
            text("好，我看完给你回", .me, 280)
        ]

        var fileHelper = Conversation(title: "文件传输助手", avatarIndex: 4)
        fileHelper.messages = [
            text("项目排期_v3.xlsx", .me, 1440)
        ]

        conversations = [groupChat, yaya, mama, cheng, fileHelper]

        moments = [
            Moment(author: "小雅",
                   avatarIndex: 0,
                   text: "周末的展真的很值得去，推荐给大家～",
                   media: demoImageName,
                   time: now.addingTimeInterval(-3600),
                   likes: 12),
            Moment(author: "陈工",
                   avatarIndex: 1,
                   text: "终于把线上那个内存泄漏修了，睡个好觉。",
                   time: now.addingTimeInterval(-7200),
                   likes: 8),
            Moment(author: "妈妈",
                   avatarIndex: 2,
                   text: "今天包了饺子，孩子不在家，冻了一冰箱。",
                   time: now.addingTimeInterval(-86400),
                   likes: 21)
        ]

        save()
    }
}

// MARK: - 快照结构（本机持久化 / 跨设备备份共用）

struct ChatSnapshot: Codable {
    var me: MeProfile
    var friends: [Friend]
    var requests: [FriendRequest]
    var conversations: [Conversation]
    var moments: [Moment]
}
