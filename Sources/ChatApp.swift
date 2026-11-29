//
//  ChatApp.swift
//  微信 / QQ 风格聊天 App（SwiftUI 单文件版）
//
//  使用方式：
//  1. Xcode → New Project → iOS App（Interface 选 SwiftUI，Language 选 Swift，名称随意）
//  2. 删掉模板自动生成的 ContentView.swift 和 <项目名>App.swift
//  3. 把本文件拖进项目（勾选 Copy items if needed），Deployment Target 设为 iOS 17.0 以上
//  4. 直接 Run
//

import SwiftUI
import Foundation
import UIKit

// MARK: - 应用入口

@main
struct ChatApp: App {
    @StateObject private var store = ChatStore()

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environmentObject(store)
        }
    }
}

// MARK: - 底部四个 Tab

struct RootTabView: View {
    var body: some View {
        TabView {
            NavigationStack {
                ChatListView()
            }
            .tabItem { Label("微信", systemImage: "message.fill") }

            NavigationStack {
                PlaceholderView(title: "通讯录", icon: "person.2.fill", desc: "这里可以放好友列表、群聊列表")
            }
            .tabItem { Label("通讯录", systemImage: "person.2.fill") }

            NavigationStack {
                PlaceholderView(title: "发现", icon: "safari.fill", desc: "这里可以放朋友圈、视频号")
            }
            .tabItem { Label("发现", systemImage: "safari.fill") }

            NavigationStack {
                PlaceholderView(title: "我", icon: "person.crop.circle.fill", desc: "这里可以放个人中心、设置")
            }
            .tabItem { Label("我", systemImage: "person.crop.circle.fill") }
        }
        .tint(Color.weChatGreen)
    }
}

struct PlaceholderView: View {
    let title: String
    let icon: String
    let desc: String

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 54))
                .foregroundStyle(.tertiary)
            Text(desc)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.weChatBackground)
        .navigationTitle(title)
    }
}

// MARK: - 会话列表

struct ChatListView: View {
    @EnvironmentObject private var store: ChatStore
    @State private var query = ""

    private var filtered: [Conversation] {
        let list = store.sortedConversations
        let keyword = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !keyword.isEmpty else { return list }
        return list.filter { conversation in
            conversation.name.localizedCaseInsensitiveContains(keyword)
                || conversation.messages.contains { $0.text.localizedCaseInsensitiveContains(keyword) }
        }
    }

    var body: some View {
        List {
            ForEach(filtered) { conversation in
                NavigationLink {
                    ChatDetailView(conversationID: conversation.id)
                } label: {
                    ConversationRow(conversation: conversation)
                }
                .listRowInsets(EdgeInsets(top: 0, leading: 14, bottom: 0, trailing: 14))
                .listRowSeparator(.hidden)
                .listRowBackground(conversation.isPinned ? Color.weChatRowPinned : Color.weChatBackground)
                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                    Button(role: .destructive) {
                        store.delete(conversation.id)
                    } label: {
                        Label("删除", systemImage: "trash")
                    }
                }
                .swipeActions(edge: .leading, allowsFullSwipe: false) {
                    Button {
                        store.togglePin(conversation.id)
                    } label: {
                        Label(conversation.isPinned ? "取消置顶" : "置顶",
                              systemImage: conversation.isPinned ? "pin.slash" : "pin")
                    }
                    .tint(.orange)
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Color.weChatBackground)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "搜索")
        .navigationTitle("微信")
    }
}

struct ConversationRow: View {
    let conversation: Conversation

    var body: some View {
        HStack(spacing: 12) {
            ZStack(alignment: .topTrailing) {
                AvatarView(name: conversation.name, index: conversation.avatarColorIndex, size: 48)
                if conversation.unreadCount > 0 {
                    Text(conversation.unreadCount > 99 ? "99+" : "\(conversation.unreadCount)")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Color.red))
                        .offset(x: 7, y: -7)
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Text(conversation.name)
                        .font(.system(size: 16, weight: .medium))
                        .lineLimit(1)
                    Spacer(minLength: 8)
                    Text(TimeFormat.list(conversation.lastTime))
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 5) {
                    if conversation.isMuted {
                        Image(systemName: "bell.slash.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    Text(conversation.previewText)
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Spacer(minLength: 6)
                    if conversation.isMineLast {
                        Image(systemName: "checkmark")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(.vertical, 11)
        .contentShape(Rectangle())
    }
}

// MARK: - 聊天详情页

struct ChatDetailView: View {
    let conversationID: UUID

    @EnvironmentObject private var store: ChatStore
    @State private var draft = ""
    @FocusState private var inputFocused: Bool

    private var conversation: Conversation {
        store.conversation(id: conversationID) ?? Conversation(name: "会话", avatarColorIndex: 0)
    }

    private var isTyping: Bool { store.typingIDs.contains(conversationID) }

    private var lastAnchor: String {
        if isTyping { return "typing" }
        return conversation.messages.last?.id.uuidString ?? "top"
    }

    private var entries: [ChatEntry] {
        var result: [ChatEntry] = []
        var lastTime: Date?
        for message in conversation.messages {
            if lastTime == nil || message.time.timeIntervalSince(lastTime!) > 300 {
                result.append(.time(message.time))
            }
            result.append(.message(message))
            lastTime = message.time
        }
        return result
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(entries) { entry in
                        switch entry {
                        case .time(let date):
                            TimeSeparator(date: date)
                                .id(entry.id)
                        case .message(let message):
                            MessageRow(message: message,
                                       peerName: conversation.name,
                                       peerIndex: conversation.avatarColorIndex)
                                .id(entry.id)
                        }
                    }

                    if isTyping {
                        HStack(alignment: .top, spacing: 8) {
                            AvatarView(name: conversation.name,
                                       index: conversation.avatarColorIndex,
                                       size: 38)
                                .padding(.top, 2)
                            TypingBubble()
                            Spacer(minLength: 56)
                        }
                        .id("typing")
                    }
                }
                .padding(.horizontal, 12)
                .padding(.top, 10)
                .padding(.bottom, 14)
                .id("top")
            }
            .background(Color.weChatBackground)
            .scrollDismissesKeyboard(.interactively)
            .onAppear {
                store.activeConversationID = conversationID
                store.markRead(conversationID)
                DispatchQueue.main.async {
                    proxy.scrollTo(lastAnchor, anchor: .bottom)
                }
            }
            .onDisappear {
                if store.activeConversationID == conversationID {
                    store.activeConversationID = nil
                }
            }
            .onChange(of: conversation.messages.count) { _, _ in
                scrollToBottom(proxy, animated: true)
            }
            .onChange(of: store.typingIDs) { _, _ in
                scrollToBottom(proxy, animated: true)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                VStack(spacing: 1) {
                    Text(conversation.name)
                        .font(.system(size: 17, weight: .semibold))
                    if isTyping {
                        Text("对方正在输入…")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 17, weight: .semibold))
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            inputBar
        }
    }

    private func scrollToBottom(_ proxy: ScrollViewProxy, animated: Bool) {
        let anchor = lastAnchor
        guard anchor != "top" else { return }
        DispatchQueue.main.async {
            if animated {
                withAnimation(.easeOut(duration: 0.22)) {
                    proxy.scrollTo(anchor, anchor: .bottom)
                }
            } else {
                proxy.scrollTo(anchor, anchor: .bottom)
            }
        }
    }

    // MARK: 底部输入栏

    private var inputBar: some View {
        VStack(spacing: 0) {
            Divider()

            HStack(alignment: .bottom, spacing: 10) {
                Button {
                } label: {
                    Image(systemName: "waveform")
                        .font(.system(size: 22))
                        .foregroundStyle(.primary)
                        .frame(width: 30, height: 34)
                }

                HStack(alignment: .bottom, spacing: 8) {
                    TextField("发送消息…", text: $draft, axis: .vertical)
                        .textFieldStyle(.plain)
                        .font(.system(size: 16))
                        .lineLimit(1...4)
                        .focused($inputFocused)
                        .padding(.vertical, 8)

                    Button {
                        draft += "😄"
                    } label: {
                        Image(systemName: "face.smiling")
                            .font(.system(size: 19))
                            .foregroundStyle(.primary)
                            .padding(.bottom, 8)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 2)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.weChatInputField)
                )

                if draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Button {
                    } label: {
                        Image(systemName: "plus.circle")
                            .font(.system(size: 24))
                            .foregroundStyle(.secondary)
                            .frame(width: 30, height: 34)
                    }
                } else {
                    Button {
                        store.send(draft, to: conversationID)
                        draft = ""
                    } label: {
                        Text("发送")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 15)
                            .padding(.vertical, 9)
                            .background(Capsule().fill(Color.weChatGreen))
                    }
                    .transition(.opacity.combined(with: .scale))
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(Color.weChatBar)
            .animation(.easeInOut(duration: 0.15), value: draft.isEmpty)
        }
    }
}

enum ChatEntry: Identifiable {
    case time(Date)
    case message(Message)

    var id: String {
        switch self {
        case .time(let date):
            return "t-\(date.timeIntervalSince1970)"
        case .message(let message):
            return message.id.uuidString
        }
    }
}

// MARK: - 气泡行

struct MessageRow: View {
    let message: Message
    let peerName: String
    let peerIndex: Int

    private let myAvatarIndex = 6

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            if message.isMine {
                Spacer(minLength: 56)
            } else {
                AvatarView(name: peerName, index: peerIndex, size: 38)
                    .padding(.top, 2)
            }

            Text(message.text)
                .font(.system(size: 16))
                .foregroundStyle(.primary)
                .padding(.leading, message.isMine ? 13 : 21)
                .padding(.trailing, message.isMine ? 21 : 13)
                .padding(.vertical, 9)
                .background(
                    BubbleShape(isMine: message.isMine)
                        .fill(message.isMine ? Color.bubbleMine : Color.bubbleOther)
                )

            if message.isMine {
                AvatarView(name: "我", index: myAvatarIndex, size: 38)
                    .padding(.top, 2)
            } else {
                Spacer(minLength: 56)
            }
        }
    }
}

struct TimeSeparator: View {
    let date: Date

    var body: some View {
        Text(TimeFormat.separator(date))
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
    }
}

struct TypingBubble: View {
    @State private var animating = false

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<3) { index in
                Circle()
                    .fill(Color.secondary.opacity(0.55))
                    .frame(width: 7, height: 7)
                    .offset(y: animating ? -3 : 2)
                    .animation(
                        .easeInOut(duration: 0.55)
                            .repeatForever()
                            .delay(Double(index) * 0.15),
                        value: animating
                    )
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.bubbleOther)
        )
        .onAppear { animating = true }
    }
}

// MARK: - 气泡形状（带小尾巴）

struct BubbleShape: Shape {
    let isMine: Bool

    private let tailWidth: CGFloat = 8
    private let corner: CGFloat = 15

    func path(in rect: CGRect) -> Path {
        let bodyRect: CGRect
        if isMine {
            bodyRect = CGRect(x: rect.minX, y: rect.minY,
                              width: max(rect.width - tailWidth, 1), height: rect.height)
        } else {
            bodyRect = CGRect(x: rect.minX + tailWidth, y: rect.minY,
                              width: max(rect.width - tailWidth, 1), height: rect.height)
        }

        var path = Path(roundedRect: bodyRect, cornerRadius: corner, style: .continuous)

        let tailTop = max(bodyRect.minY + 8, bodyRect.maxY - 24)
        var tail = Path()

        if isMine {
            let x = bodyRect.maxX
            tail.move(to: CGPoint(x: x - 1, y: tailTop))
            tail.addQuadCurve(to: CGPoint(x: rect.maxX, y: tailTop + 5.5),
                              control: CGPoint(x: x + 4, y: tailTop + 1.5))
            tail.addQuadCurve(to: CGPoint(x: x - 1, y: tailTop + 11),
                              control: CGPoint(x: x + 2.5, y: tailTop + 8))
        } else {
            let x = bodyRect.minX
            tail.move(to: CGPoint(x: x + 1, y: tailTop))
            tail.addQuadCurve(to: CGPoint(x: rect.minX, y: tailTop + 5.5),
                              control: CGPoint(x: x - 4, y: tailTop + 1.5))
            tail.addQuadCurve(to: CGPoint(x: x + 1, y: tailTop + 11),
                              control: CGPoint(x: x - 2.5, y: tailTop + 8))
        }

        path.addPath(tail)
        return path
    }
}

// MARK: - 头像

struct AvatarView: View {
    let name: String
    let index: Int
    var size: CGFloat = 46

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.16, style: .continuous)
                .fill(AvatarPalette.gradient(for: index))
            Text(String(name.prefix(1)))
                .font(.system(size: size * 0.4, weight: .semibold))
                .foregroundStyle(.white)
        }
        .frame(width: size, height: size)
    }
}

enum AvatarPalette {
    static let pairs: [[UIColor]] = [
        [UIColor(red: 0.33, green: 0.72, blue: 0.55, alpha: 1),
         UIColor(red: 0.16, green: 0.55, blue: 0.42, alpha: 1)],
        [UIColor(red: 0.42, green: 0.62, blue: 0.90, alpha: 1),
         UIColor(red: 0.26, green: 0.44, blue: 0.75, alpha: 1)],
        [UIColor(red: 0.94, green: 0.62, blue: 0.40, alpha: 1),
         UIColor(red: 0.85, green: 0.45, blue: 0.28, alpha: 1)],
        [UIColor(red: 0.72, green: 0.55, blue: 0.86, alpha: 1),
         UIColor(red: 0.55, green: 0.36, blue: 0.72, alpha: 1)],
        [UIColor(red: 0.45, green: 0.78, blue: 0.82, alpha: 1),
         UIColor(red: 0.25, green: 0.60, blue: 0.68, alpha: 1)],
        [UIColor(red: 0.94, green: 0.52, blue: 0.58, alpha: 1),
         UIColor(red: 0.82, green: 0.33, blue: 0.44, alpha: 1)],
        [UIColor(red: 0.62, green: 0.62, blue: 0.66, alpha: 1),
         UIColor(red: 0.43, green: 0.43, blue: 0.47, alpha: 1)]
    ]

    static func gradient(for index: Int) -> LinearGradient {
        let pair = pairs[abs(index) % pairs.count]
        return LinearGradient(
            colors: [Color(uiColor: pair[0]), Color(uiColor: pair[1])],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

// MARK: - 配色

extension Color {
    static let weChatGreen = Color(red: 0.03, green: 0.76, blue: 0.38)

    static let weChatBackground = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.09, green: 0.09, blue: 0.09, alpha: 1)
            : UIColor(red: 0.93, green: 0.93, blue: 0.93, alpha: 1)
    })

    static let weChatBar = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.11, green: 0.11, blue: 0.12, alpha: 1)
            : UIColor(red: 0.97, green: 0.97, blue: 0.97, alpha: 1)
    })

    static let weChatInputField = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.17, green: 0.17, blue: 0.18, alpha: 1)
            : .white
    })

    static let bubbleMine = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.25, green: 0.47, blue: 0.32, alpha: 1)
            : UIColor(red: 0.58, green: 0.93, blue: 0.41, alpha: 1)
    })

    static let bubbleOther = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.17, green: 0.17, blue: 0.18, alpha: 1)
            : .white
    })

    static let weChatRowPinned = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.14, green: 0.14, blue: 0.14, alpha: 1)
            : UIColor(red: 0.89, green: 0.89, blue: 0.89, alpha: 1)
    })
}

// MARK: - 时间格式

enum TimeFormat {
    private static let calendar = Calendar.current

    static func list(_ date: Date) -> String {
        if calendar.isDateInToday(date) { return hourMinute(date) }
        if calendar.isDateInYesterday(date) { return "昨天" }
        if daysBetween(date, Date()) < 7 { return weekday(date) }
        return shortDate(date)
    }

    static func separator(_ date: Date) -> String {
        if calendar.isDateInToday(date) { return hourMinute(date) }
        if calendar.isDateInYesterday(date) { return "昨天 " + hourMinute(date) }
        if daysBetween(date, Date()) < 7 { return weekday(date) + " " + hourMinute(date) }
        return "\(calendar.component(.month, from: date))月\(calendar.component(.day, from: date))日 " + hourMinute(date)
    }

    private static func daysBetween(_ date: Date, _ other: Date) -> Int {
        let start = calendar.startOfDay(for: date)
        let end = calendar.startOfDay(for: other)
        return abs(calendar.dateComponents([.day], from: start, to: end).day ?? 0)
    }

    private static func hourMinute(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }

    private static func weekday(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "EEEE"
        return formatter.string(from: date)
    }

    private static func shortDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MM/dd"
        return formatter.string(from: date)
    }
}

// MARK: - 数据模型

enum MessageSender: String, Codable {
    case me
    case other
}

struct Message: Identifiable, Codable, Hashable {
    var id = UUID()
    var text: String
    var sender: MessageSender
    var time = Date()

    var isMine: Bool { sender == .me }
}

struct Conversation: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var avatarColorIndex: Int
    var messages: [Message] = []
    var unreadCount: Int = 0
    var isPinned: Bool = false
    var isMuted: Bool = false

    var lastText: String { messages.last?.text ?? "" }
    var lastTime: Date { messages.last?.time ?? Date() }
    var previewText: String { messages.last?.text ?? "" }
    var isMineLast: Bool { messages.last?.isMine ?? false }
}

// MARK: - 数据仓库

@MainActor
final class ChatStore: ObservableObject {
    @Published private(set) var conversations: [Conversation] = []
    @Published var typingIDs: Set<UUID> = []
    @Published var activeConversationID: UUID?

    private let storageKey = "wechat.style.chat.conversations"
    private var replyTasks: [UUID: Task<Void, Never>] = [:]

    init() {
        load()
    }

    var sortedConversations: [Conversation] {
        conversations.sorted { lhs, rhs in
            if lhs.isPinned != rhs.isPinned { return lhs.isPinned }
            return lhs.lastTime > rhs.lastTime
        }
    }

    func conversation(id: UUID) -> Conversation? {
        conversations.first { $0.id == id }
    }

    func send(_ text: String, to id: UUID) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        append(Message(text: trimmed, sender: .me), to: id)
        scheduleAutoReply(for: id)
    }

    func append(_ message: Message, to id: UUID) {
        guard let index = conversations.firstIndex(where: { $0.id == id }) else { return }
        conversations[index].messages.append(message)
        if message.sender == .other, activeConversationID != id {
            conversations[index].unreadCount += 1
        }
        save()
    }

    func markRead(_ id: UUID) {
        guard let index = conversations.firstIndex(where: { $0.id == id }),
              conversations[index].unreadCount != 0 else { return }
        conversations[index].unreadCount = 0
        save()
    }

    func togglePin(_ id: UUID) {
        guard let index = conversations.firstIndex(where: { $0.id == id }) else { return }
        conversations[index].isPinned.toggle()
        save()
    }

    func delete(_ id: UUID) {
        replyTasks[id]?.cancel()
        replyTasks[id] = nil
        typingIDs.remove(id)
        conversations.removeAll { $0.id == id }
        save()
    }

    private func scheduleAutoReply(for id: UUID) {
        replyTasks[id]?.cancel()
        typingIDs.insert(id)

        replyTasks[id] = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard let self, !Task.isCancelled else { return }
            self.typingIDs.remove(id)
            guard self.conversations.contains(where: { $0.id == id }) else { return }
            let reply = Self.replies.randomElement() ?? "收到～"
            self.append(Message(text: reply, sender: .other), to: id)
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

    // MARK: 持久化

    private func save() {
        guard let data = try? JSONEncoder().encode(conversations) else { return }
        UserDefaults.standard.set(data, forKey: storageKey)
    }

    private func load() {
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode([Conversation].self, from: data),
           !decoded.isEmpty {
            conversations = decoded
        } else {
            conversations = Self.seed
        }
    }

    private static var seed: [Conversation] {
        let now = Date()

        func msg(_ text: String, _ sender: MessageSender, _ minutesAgo: Double) -> Message {
            Message(text: text, sender: sender, time: now.addingTimeInterval(-minutesAgo * 60))
        }

        return [
            Conversation(
                name: "产品设计群",
                avatarColorIndex: 1,
                messages: [
                    msg("周会改到明早十点，记得把原型带上", .other, 620),
                    msg("好的，我今晚整理完发群里", .me, 600),
                    msg("设计稿我看过了，首页那块留白再大一点会更好看", .other, 58),
                    msg("收到，明天调整一版", .me, 42),
                    msg("辛苦啦 🙏", .other, 30)
                ],
                unreadCount: 2,
                isPinned: true
            ),
            Conversation(
                name: "小雅",
                avatarColorIndex: 0,
                messages: [
                    msg("在干嘛呢", .other, 240),
                    msg("刚下班，在地铁上", .me, 232),
                    msg("周末一起去看展吗，798 那边有个新展", .other, 20),
                    msg("好啊，几点？", .me, 12),
                    msg("下午两点吧，我提前买票", .other, 6)
                ],
                unreadCount: 1
            ),
            Conversation(
                name: "妈妈",
                avatarColorIndex: 2,
                messages: [
                    msg("吃饭了没有", .other, 180),
                    msg("吃了，今天加班到八点", .me, 170),
                    msg("别老熬夜，早点睡", .other, 165)
                ]
            ),
            Conversation(
                name: "公司通知群",
                avatarColorIndex: 3,
                messages: [
                    msg("【通知】下周一机房维护，办公区网络 18:00-22:00 暂停", .other, 300)
                ],
                isMuted: true
            ),
            Conversation(
                name: "文件传输助手",
                avatarColorIndex: 4,
                messages: [
                    msg("项目排期_v3.xlsx", .me, 1440)
                ]
            )
        ]
    }
}
